import Foundation
import ImageIO
import UniformTypeIdentifiers

extension Role {
    var identifiers: [String] {
        let identifiers: [String]
        let numbers: [Int]
        switch self {
        case .arrow:     (identifiers, numbers) = (["Arrow", "ArrowS", "ArrowCtx"], [24])
        case .help:      (identifiers, numbers) = ([], [40])
        case .appStarting: (identifiers, numbers) = ([], [4])
        case .wait:      (identifiers, numbers) = (["Wait"], [])
        case .crosshair: (identifiers, numbers) = ([], [7, 8])
        case .iBeam:     (identifiers, numbers) = (["IBeam", "IBeamS", "IBeamXOR"], [])
        case .no:        (identifiers, numbers) = ([], [3])
        case .sizeNS:    (identifiers, numbers) = ([], [21, 22, 23, 31, 32, 36])
        case .sizeWE:    (identifiers, numbers) = ([], [17, 18, 19, 27, 28, 38])
        case .sizeNWSE:  (identifiers, numbers) = ([], [33, 34, 35])
        case .sizeNESW:  (identifiers, numbers) = ([], [29, 30, 37])
        case .sizeAll:   (identifiers, numbers) = (["Move"], [11, 39])
        case .hand:      (identifiers, numbers) = ([], [13, 12])
        case .pen, .upArrow: return []
        }
        return identifiers.map { "com.apple.coregraphics." + $0 } + numbers.map { "com.apple.cursor.\($0)" }
    }
}

private extension Cursor {
    func strip(width: Int) throws -> Data {
        let height = width * frames.count
        let canvas = try bitmap(width: width, height: height)
        for (i, frame) in frames.enumerated() {
            // Quartz coordinates start at the bottom. Mousecape reads the top frame first.
            canvas.draw(frame, in: CGRect(x: 0, y: height - (i + 1) * width, width: width, height: width))
        }
        let png = NSMutableData()
        guard let image = canvas.makeImage(),
              let sink = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)
        else { throw StudioError("无法创建动画图像。") }
        CGImageDestinationAddImage(sink, image, nil)
        guard CGImageDestinationFinalize(sink) else { throw StudioError("无法编码 PNG 图像。") }
        return png as Data
    }

    func dictionary() throws -> [String: Any] {
        ["FrameCount": frames.count, "FrameDuration": duration,
         "PointsHigh": 48.0, "PointsWide": 48.0, "HotSpotX": hotspot.x, "HotSpotY": hotspot.y,
         "Representations": try [strip(width: 48), strip(width: 96)]]
    }
}

extension Theme {
    func cape(asArrow: Bool = false) throws -> Data {
        var cursors: [String: [String: Any]] = [:]
        for entry in asArrow ? [current] : entries {
            let ids = asArrow || isPNG ? ["com.apple.coregraphics.Arrow"] : entry.role.identifiers
            guard !ids.isEmpty else { continue }
            let value = try entry.dictionary()
            for id in ids {
                guard cursors[id] == nil else { throw StudioError("指针映射重复，无法导出。") }
                cursors[id] = value
            }
        }
        guard !cursors.isEmpty else { throw StudioError("这组指针没有对应的 Mac 用途，请将当前指针导出为箭头。") }
        let metadata: [String: Any] = [
            "Author": "Yuntu Tech", "CapeName": asArrow ? "\(name) · \(current.role.label)箭头" : name,
            "Identifier": "cn.yuntuagi.cursorstudio." + UUID().uuidString,
            "Version": 2.0, "MinimumVersion": 2.0, "CapeVersion": 1.0,
            "Animate": true, "Cloud": false, "HiDPI": true, "Cursors": cursors
        ]
        return try PropertyListSerialization.data(fromPropertyList: metadata, format: .xml, options: 0)
    }
}
