import Foundation
import ImageIO
import zlib

struct StudioError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum Role: String, CaseIterable {
    case arrow = "Arrow", help = "Help", appStarting = "AppStarting", wait = "Wait"
    case crosshair = "Crosshair", iBeam = "IBeam", pen = "Pen", no = "No"
    case sizeNS = "SizeNS", sizeWE = "SizeWE", sizeNWSE = "SizeNWSE", sizeNESW = "SizeNESW"
    case sizeAll = "SizeAll", upArrow = "UpArrow", hand = "Hand"

    var label: String {
        switch self {
        case .arrow: return "正常选择"
        case .help: return "帮助选择"
        case .appStarting: return "后台运行"
        case .wait: return "忙碌"
        case .crosshair: return "精确选择"
        case .iBeam: return "文本选择"
        case .pen: return "手写输入"
        case .no: return "不可用"
        case .sizeNS: return "垂直调整"
        case .sizeWE: return "水平调整"
        case .sizeNWSE: return "对角调整一"
        case .sizeNESW: return "对角调整二"
        case .sizeAll: return "移动"
        case .upArrow: return "候选选择"
        case .hand: return "链接选择"
        }
    }

    // render.cjs appends the stable role key to each localized filename.
    static func identify(file: String?, label: String?) -> Role? {
        guard let file else { return allCases.first { $0.label == label } }
        guard file.hasSuffix(".ani") || file.hasSuffix(".cur"),
              let key = file.dropLast(4).split(separator: "-", omittingEmptySubsequences: false).last
        else { return nil }
        return Role(rawValue: String(key))
    }
}

private struct Style: Decodable {
    struct Entry: Decodable {
        let file: String?
        let label: String?
        let frames: [String]
        let hots: [[Int]]
        let rate: Int
    }
    let name: String?
    let data: [Entry]

    func prepare(hotspots: [Role: CGPoint]) throws -> [Cursor] {
        guard (1...15).contains(data.count) else { throw StudioError("每种画风需要 1 至 15 枚指针。") }
        var roles = Set<Role>()
        return try data.enumerated().map { offset, entry in
            guard let role = Role.identify(file: entry.file, label: entry.label) else {
                throw StudioError("无法识别第 \(offset + 1) 枚指针的用途。")
            }
            guard roles.insert(role).inserted else { throw StudioError("「\(role.label)」重复出现。") }
            let count = entry.frames.count
            // The renderer stores each animation interval as an unsigned 32-bit count of 1/60 s ticks.
            guard (1...64).contains(count), UInt32(exactly: entry.rate) != nil, count == 1 || entry.rate > 0 else {
                throw StudioError("「\(role.label)」帧数或动画速度无效。")
            }
            guard entry.hots.count > 1, entry.hots[1].count == 2,
                  entry.hots[1].allSatisfy({ (0..<48).contains($0) }) else {
                throw StudioError("「\(role.label)」的热点坐标应在 0 至 47 之间。")
            }
            let original = CGPoint(x: entry.hots[1][0], y: entry.hots[1][1])
            let frames = try entry.frames.enumerated().map { index, encoded in
                try autoreleasepool {
                    guard let png = Data(base64Encoded: encoded), let image = try? normalizedImage(png) else {
                        throw StudioError("「\(role.label)」第 \(index + 1) 帧不是有效的 PNG 图片。")
                    }
                    return image
                }
            }
            return Cursor(role: role, frames: frames, duration: count == 1 ? 1 : Double(entry.rate) / 60,
                          original: original, hotspot: hotspots[role] ?? original)
        }
    }
}

struct Cursor {
    let role: Role
    let frames: [CGImage]
    let duration: Double
    let original: CGPoint
    var hotspot: CGPoint
}

struct Theme {
    private let styles: [Style]
    private let title: String
    private var adjustments: [Int: [Role: CGPoint]] = [:]
    let styleNames: [String]
    private(set) var styleIndex = 0
    private(set) var roleIndex = 0
    private(set) var entries: [Cursor] = []

    var current: Cursor { entries[roleIndex] }
    var isPNG: Bool { styles.isEmpty }
    var name: String { isPNG ? title : "\(title) · \(styleNames[styleIndex])" }

    init(url: URL, styleIndex: Int = 0) throws {
        let limit = 64 * 1024 * 1024
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, let size = info.fileSize, size < limit else {
            throw StudioError("请选择小于 64 MiB 的 PNG 图片或光标试用页。")
        }
        let bytes = try Data(contentsOf: url)
        guard bytes.count < limit else { throw StudioError("导入文件过大。") }
        let filename = cleanName(url.deletingPathExtension().lastPathComponent, fallback: "YT")
        if url.pathExtension.lowercased() == "png" {
            guard styleIndex == 0 else { throw StudioError("单张 PNG 只有一种画风。") }
            title = filename
            styles = []
            styleNames = ["单张 PNG"]
            entries = [Cursor(role: .arrow, frames: [try normalizedImage(bytes)], duration: 1,
                              original: .zero, hotspot: .zero)]
            return
        }

        // The YT template embeds one JSON assignment on its own line. Never load HTML into a web view.
        guard let html = String(data: bytes, encoding: .utf8) else { throw StudioError("试用页需要使用 UTF-8 编码。") }
        let script = html.range(of: "<script>")?.upperBound ?? html.startIndex
        guard let start = html[script...].range(of: "const schemes=")?.upperBound,
              let line = html[start...].split(maxSplits: 1, whereSeparator: \.isNewline).first,
              let end = line.lastIndex(of: ";"),
              let decoded = try? JSONDecoder().decode([Style].self, from: Data(line[..<end].utf8)),
              !decoded.isEmpty else {
            throw StudioError("无法读取试用页，请导入离线工坊生成的 HTML 或透明 PNG。")
        }
        if let start = html.range(of: "<title>")?.upperBound,
           let end = html[start...].range(of: " · 光标试用</title>")?.lowerBound {
            // Reverse the three escapes performed by kit.cjs and the offline studio, once.
            let heading = html[start..<end].replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&amp;", with: "&")
            title = cleanName(heading, fallback: filename)
        } else {
            title = filename
        }
        styles = decoded
        styleNames = decoded.enumerated().map { i, style in
            cleanName(style.name ?? "", fallback: "画风 \(i + 1)")
        }
        try selectStyle(styleIndex)
    }

    mutating func selectStyle(_ index: Int) throws {
        guard styles.indices.contains(index) else { throw StudioError("画风序号应在 1 至 \(styles.count) 之间。") }
        let previous = entries.isEmpty ? nil : current.role
        // Finish validation first. Keep only the selected style's decoded pixels in memory.
        let next = try styles[index].prepare(hotspots: adjustments[index] ?? [:])
        entries = next
        styleIndex = index
        roleIndex = next.firstIndex { $0.role == previous } ?? 0
    }

    mutating func selectRole(_ index: Int) {
        if entries.indices.contains(index) { roleIndex = index }
    }

    mutating func setHotspot(_ point: CGPoint) {
        guard (0...47).contains(point.x), (0...47).contains(point.y) else { return }
        adjustments[styleIndex, default: [:]][current.role] = point
        entries[roleIndex].hotspot = point
    }

    mutating func restoreHotspot() { setHotspot(current.original) }
}

private func cleanName(_ text: String, fallback: String) -> String {
    let invalid = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/:"))
    let name = String(text.prefix(60)).components(separatedBy: invalid).joined(separator: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    return name.isEmpty ? fallback : name
}

func bitmap(width: Int, height: Int) throws -> CGContext {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: width, height: height,
                                  bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw StudioError("无法创建透明图像。") }
    context.interpolationQuality = .high
    return context
}

// PNG packs sub-byte samples separately on each row of each Adam7 pass.
private func scanlineLengths(width: Int, height: Int, depth: Int, color: UInt8, adam7: Bool) -> [Int]? {
    guard (1...4096).contains(width), (1...4096).contains(height) else { return nil }
    let channels: Int
    switch color {
    case 0 where [1, 2, 4, 8, 16].contains(depth): channels = 1
    case 2 where depth == 8 || depth == 16: channels = 3
    case 3 where [1, 2, 4, 8].contains(depth): channels = 1
    case 4 where depth == 8 || depth == 16: channels = 2
    case 6 where depth == 8 || depth == 16: channels = 4
    default: return nil
    }
    let passes = adam7 ? [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4),
                           (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)] : [(0, 0, 1, 1)]
    var lengths: [Int] = []
    for (x, y, dx, dy) in passes where x < width && y < height {
        let columns = (width - x + dx - 1) / dx
        let rows = (height - y + dy - 1) / dy
        let bytes = 1 + (columns * channels * depth + 7) / 8  // filter byte, then packed samples
        lengths.append(contentsOf: repeatElement(bytes, count: rows))
    }
    return lengths
}

// ImageIO may report .statusComplete after decoding only part of a frame.
// Validate the single zlib stream across all IDAT chunks using only one row of pixel storage.
private func intactPNG(_ data: Data) -> Bool {
    guard data.count >= 33, data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else { return false }
    return data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
        func word(at offset: Int) -> UInt32 {
            UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
        }
        guard word(at: 8) == 13, bytes[12..<16].elementsEqual("IHDR".utf8),
              bytes[26] == 0, bytes[27] == 0, bytes[28] <= 1,
              let lengths = scanlineLengths(width: Int(word(at: 16)), height: Int(word(at: 20)),
                                            depth: Int(bytes[24]), color: bytes[25], adam7: bytes[28] == 1),
              let longest = lengths.max(), let base = bytes.bindMemory(to: UInt8.self).baseAddress
        else { return false }

        var stream = z_stream()
        guard inflateInit_(&stream, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return false }
        let row = UnsafeMutablePointer<UInt8>.allocate(capacity: longest)
        defer { inflateEnd(&stream); row.deallocate() }
        var index = 0
        var complete = false
        stream.next_out = row
        stream.avail_out = UInt32(lengths[index])

        var offset = 8
        while bytes.count - offset >= 12 {
            let size = Int(word(at: offset))
            guard size <= bytes.count - offset - 12 else { return false }
            let type = bytes[(offset + 4)..<(offset + 8)]
            let body = base.advanced(by: offset + 4)
            guard crc32(0, body, UInt32(4 + size)) == word(at: offset + 8 + size) else { return false }
            offset += 12 + size
            if type.elementsEqual("IEND".utf8) { return complete && size == 0 && offset == bytes.count }
            guard type.elementsEqual("IDAT".utf8) else { continue }
            stream.next_in = UnsafeMutablePointer(mutating: body.advanced(by: 4))
            stream.avail_in = UInt32(size)
            while stream.avail_in > 0 {
                guard !complete else { return false }
                let result = inflate(&stream, Z_NO_FLUSH)
                guard result == Z_OK || result == Z_STREAM_END else { return false }
                if stream.avail_out == 0 {
                    guard index < lengths.count, row.pointee <= 4 else { return false }
                    index += 1
                    // Allow the zlib checksum after the last row, but reject even one extra pixel byte.
                    stream.next_out = row
                    stream.avail_out = index < lengths.count ? UInt32(lengths[index]) : 1
                }
                if result == Z_STREAM_END {
                    guard index == lengths.count else { return false }
                    complete = true
                }
            }
        }
        return false
    }
}

private func normalizedImage(_ data: Data) throws -> CGImage {
    // Check dimensions before decoding and retain only a 96 px square, even for very large PNGs.
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 96,
        kCGImageSourceShouldCacheImmediately: true
    ]
    guard intactPNG(data),
          let source = CGImageSourceCreateWithData(data as CFData, nil),
          CGImageSourceGetCount(source) == 1,
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int, (1...4096).contains(width),
          let height = properties[kCGImagePropertyPixelHeight] as? Int, (1...4096).contains(height),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
          CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else {
        throw StudioError("请选择有效的 PNG 图片，宽高均不可超过 4096 像素。")
    }
    let canvas = try bitmap(width: 96, height: 96)
    let scale = 96 / CGFloat(max(width, height))
    let w = CGFloat(width) * scale, h = CGFloat(height) * scale
    canvas.draw(image, in: CGRect(x: 0, y: 96 - h, width: w, height: h))
    guard let result = canvas.makeImage() else { throw StudioError("无法生成指针预览。") }
    return result
}
