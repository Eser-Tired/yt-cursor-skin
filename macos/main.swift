import AppKit
import UniformTypeIdentifiers

func export(_ args: [String]) throws {
    let usage = StudioError("用法：CursorStudio --export 输入文件 输出.cape [画风序号]，或 --check 输入文件 输出.cape")
    guard (args.first == "--check" && args.count == 3) ||
          (args.first == "--export" && (3...4).contains(args.count)),
          !args[1].isEmpty, !args[2].isEmpty else { throw usage }
    let output = URL(fileURLWithPath: args[2])
    guard output.pathExtension.lowercased() == "cape" else { throw usage }
    var index = 0
    if args.count == 4 {
        guard let number = Int(args[3]), number > 0 else { throw usage }
        index = number - 1
    }
    let theme = try Theme(url: URL(fileURLWithPath: args[1]), styleIndex: index)
    try theme.cape().write(to: output, options: .withoutOverwriting)
    if args[0] == "--check" {
        print(theme.entries.count)
    } else {
        print("已导出「\(theme.name)」到 \(output.path)")
    }
}

// Run the non-interactive paths before creating NSApplication or any GUI objects.
let arguments = Array(CommandLine.arguments.dropFirst())
let smoke = arguments == ["--smoke"]
if !arguments.isEmpty && !smoke {
    do {
        try export(arguments)
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("导出失败：\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

final class Board: NSView {
    override var isFlipped: Bool { true }
    private let editor = NSRect(x: 0, y: 0, width: 292, height: 292)
    private let sample = NSRect(x: 316, y: 0, width: 348, height: 292)
    private var imageRect: NSRect { editor.insetBy(dx: 14, dy: 14) }
    private var images: [NSImage] = []
    private var index = 0
    private var timer: Timer?
    private var hotspot = NSPoint.zero
    var didEdit: ((NSPoint) -> Void)?

    func show(_ cursor: Cursor) {
        timer?.invalidate()
        index = 0
        images = cursor.frames.map { NSImage(cgImage: $0, size: NSSize(width: 48, height: 48)) }
        refresh(cursor.hotspot)
        if images.count > 1 {
            timer = Timer.scheduledTimer(withTimeInterval: cursor.duration, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.index = (self.index + 1) % self.images.count
                self.refresh(self.hotspot)
            }
        }
    }

    func refresh(_ point: NSPoint) {
        hotspot = point
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    override func resetCursorRects() {
        guard !images.isEmpty else { return }
        addCursorRect(imageRect, cursor: .crosshair)
        addCursorRect(sample, cursor: NSCursor(image: images[index], hotSpot: hotspot))
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard !images.isEmpty, imageRect.contains(point) else { return }
        let x = floor((point.x - imageRect.minX) * 48 / imageRect.width)
        let y = floor((point.y - imageRect.minY) * 48 / imageRect.height)
        didEdit?(NSPoint(x: x, y: y))
    }

    override func draw(_ dirtyRect: NSRect) {
        for rect in [editor, sample] {
            let panel = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 13, yRadius: 13)
            NSColor.controlBackgroundColor.setFill()
            panel.fill()
            NSColor.separatorColor.setStroke()
            panel.stroke()
        }
        let accent = NSColor.controlAccentColor
        for i in 0..<4 {
            for j in 0..<3 {
                let x = sample.midX + (CGFloat(i) - 1.5) * 78
                let y = sample.midY + (CGFloat(j) - 1) * 85
                accent.withAlphaComponent(0.40).setStroke()
                let ring = NSBezierPath(ovalIn: NSRect(x: x - 15, y: y - 15, width: 30, height: 30))
                ring.lineWidth = 1.5
                ring.stroke()
                accent.setFill()
                NSBezierPath(ovalIn: NSRect(x: x - 3, y: y - 3, width: 6, height: 6)).fill()
            }
        }
        if images.isEmpty {
            let hint = NSAttributedString(string: "导入图片或试用页后，在此校准", attributes: [
                .font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.secondaryLabelColor
            ])
            hint.draw(at: NSPoint(x: editor.midX - hint.size().width / 2, y: editor.midY - hint.size().height / 2))
            return
        }
        // The 264 pt square has 24 checks of 11 pt. A check spans two cursor points.
        NSColor.labelColor.withAlphaComponent(0.055).setFill()
        for row in 0..<24 {
            for col in stride(from: row % 2, to: 24, by: 2) {
                NSRect(x: 14 + col * 11, y: 14 + row * 11, width: 11, height: 11).fill()
            }
        }
        images[index].draw(in: imageRect, from: .zero, operation: .sourceOver, fraction: 1,
                           respectFlipped: true, hints: nil)
        let x = imageRect.minX + hotspot.x * imageRect.width / 48
        let y = imageRect.minY + hotspot.y * imageRect.height / 48
        let ring = NSBezierPath(ovalIn: NSRect(x: x - 6, y: y - 6, width: 12, height: 12))
        NSColor.white.setStroke()
        ring.lineWidth = 4
        ring.stroke()
        NSColor.systemRed.setStroke()
        ring.lineWidth = 2
        ring.stroke()
    }
}

final class Studio: NSObject, NSApplicationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 614),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    let board = Board()
    let styleChoice = NSPopUpButton()
    let choice = NSPopUpButton()
    private let frames = NSTextField(labelWithString: "")
    private let coords = NSTextField(labelWithString: "")
    private let use = NSTextField(labelWithString: "")
    private let scope = NSTextField(labelWithString: "")
    private let message = NSTextField(wrappingLabelWithString: "")
    private let reset = NSButton(title: "恢复原始热点", target: nil, action: #selector(restore))
    private let arrow = NSButton(title: "将当前指针导出为箭头…", target: nil, action: #selector(saveArrow))
    private let whole = NSButton(title: "导出整套主题…", target: nil, action: #selector(saveTheme))
    private var theme: Theme?

    override init() {
        super.init()
        window.title = "YT 角色光标工坊"
        window.isReleasedWhenClosed = false
        let content = window.contentView!
        func place(_ view: NSView, _ x: Int, _ top: Int, _ width: Int, _ height: Int) {
            view.frame = NSRect(x: x, y: Int(content.bounds.height) - top - height, width: width, height: height)
            content.addSubview(view)
        }
        func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular) -> NSTextField {
            let field = NSTextField(labelWithString: text)
            field.font = .systemFont(ofSize: size, weight: weight)
            return field
        }

        place(label("光标预览与校准", size: 23, weight: .semibold), 28, 21, 360, 36)
        place(NSButton(title: "离线工坊", target: self, action: #selector(make)), 424, 22, 104, 32)
        place(NSButton(title: "导入图片或试用页…", target: self, action: #selector(pick)), 530, 22, 166, 32)
        place(label("画风"), 28, 78, 36, 22)
        place(styleChoice, 65, 72, 258, 30)
        place(label("指针"), 344, 78, 36, 22)
        place(choice, 381, 72, 171, 30)
        frames.alignment = .right
        frames.textColor = .secondaryLabelColor
        place(frames, 554, 78, 138, 22)
        place(label("点击校准热点", size: 14, weight: .semibold), 28, 124, 100, 24)
        coords.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        coords.textColor = .secondaryLabelColor
        place(coords, 132, 125, 76, 22)
        place(reset, 202, 117, 122, 32)
        place(label("移动鼠标试用", size: 14, weight: .semibold), 344, 124, 110, 24)
        use.alignment = .right
        place(use, 452, 125, 240, 22)
        place(board, 28, 157, 664, 292)
        place(scope, 28, 465, 664, 23)
        let divider = NSBox()
        divider.boxType = .separator
        place(divider, 28, 500, 664, 1)
        message.font = .systemFont(ofSize: 13)
        message.maximumNumberOfLines = 2
        message.lineBreakMode = .byTruncatingTail
        place(message, 28, 514, 664, 42)
        let note = label("导出后，可用 Mousecape SwiftUI 导入主题。", size: 12)
        note.textColor = .secondaryLabelColor
        place(note, 28, 570, 300, 22)
        place(arrow, 344, 561, 198, 34)
        place(whole, 544, 561, 152, 34)
        whole.keyEquivalent = "\r"
        styleChoice.target = self
        styleChoice.action = #selector(changeStyle)
        choice.target = self
        choice.action = #selector(changeRole)
        for control in [styleChoice, choice, reset, arrow, whole] as [NSControl] {
            control.isEnabled = false
        }
        for button in [reset, arrow, whole] { button.target = self }
        board.didEdit = { [weak self] point in
            self?.theme?.setHotspot(point)
            self?.updateHotspot()
        }
        scope.stringValue = "导入透明 PNG，或从离线工坊下载光标试用页（HTML）后导入。"
        status("试用仅在本窗口内生效，导出不会更改系统设置。")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func status(_ text: String, failed: Bool = false) {
        message.stringValue = text
        message.toolTip = text
        message.textColor = failed ? .systemRed : .labelColor
    }

    func load(_ url: URL) throws {
        let next = try Theme(url: url)
        theme = next
        styleChoice.removeAllItems()
        for (index, name) in next.styleNames.enumerated() {
            // NSPopUpButton removes duplicate titles when adding items by title.
            styleChoice.menu?.addItem(withTitle: name, action: nil, keyEquivalent: "").tag = index
        }
        styleChoice.isEnabled = next.styleNames.count > 1
        showStyle()
    }

    @objc func changeStyle() {
        do {
            try theme?.selectStyle(styleChoice.indexOfSelectedItem)
            showStyle()
        } catch {
            styleChoice.selectItem(at: theme?.styleIndex ?? 0)
            status("无法切换画风：\(error.localizedDescription)", failed: true)
        }
    }

    private func showStyle() {
        guard let theme else { return }
        styleChoice.selectItem(at: theme.styleIndex)
        choice.removeAllItems()
        choice.addItems(withTitles: theme.entries.map { $0.role.label })
        choice.selectItem(at: theme.roleIndex)
        choice.isEnabled = theme.entries.count > 1
        let extra = theme.entries.filter { $0.role.identifiers.isEmpty }.map { $0.role.label }
        let mapped = theme.entries.count - extra.count
        whole.isEnabled = mapped > 0
        whole.title = theme.isPNG ? "导出箭头 .cape…" : "导出整套主题…"
        arrow.isHidden = theme.isPNG
        arrow.isEnabled = !theme.isPNG
        if theme.isPNG {
            scope.stringValue = "单张 PNG 将导出为一枚箭头，其他系统指针保持不变。"
        } else {
            scope.stringValue = "整套导出包含 \(mapped) 项。" +
                (extra.isEmpty ? "" : "\(extra.joined(separator: "、"))没有对应的 Mac 指针，可分别导出为箭头。")
        }
        showRole()
    }

    @objc func changeRole() {
        theme?.selectRole(choice.indexOfSelectedItem)
        showRole()
    }

    private func showRole() {
        guard let theme else { return }
        let cursor = theme.current
        board.show(cursor)
        updateHotspot()
        let interval = Int((cursor.duration * 1000).rounded())
        let timing = interval < 1000 ? "\(interval) 毫秒/帧" : "动态"
        frames.stringValue = cursor.frames.count == 1 ? "静态 · 1 帧" : "\(cursor.frames.count) 帧 · \(timing)"
        use.stringValue = theme.isPNG ? "仅替换默认箭头" :
            (cursor.role.identifiers.isEmpty ? "仅可单独导出为箭头" : "包含在整套主题中")
        use.textColor = cursor.role.identifiers.isEmpty ? .labelColor : .secondaryLabelColor
        status("已载入「\(theme.name)」。热点按画风和指针分别保留，试用只在本窗口内生效。")
    }

    private func updateHotspot() {
        guard let cursor = theme?.current else { return }
        let point = cursor.hotspot
        board.refresh(point)
        coords.stringValue = "(\(Int(point.x)), \(Int(point.y)))"
        reset.isEnabled = point != cursor.original
    }

    @objc func restore() {
        theme?.restoreHotspot()
        updateHotspot()
    }

    @objc func pick() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .html]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try load(url) }
        catch { status("导入失败：\(error.localizedDescription)", failed: true) }
    }

    @objc func make() {
        guard let url = Bundle.main.url(forResource: "studio", withExtension: "html"),
              NSWorkspace.shared.open(url) else {
            status("打不开离线工坊，请检查应用资源和默认浏览器。", failed: true)
            return
        }
    }

    @objc func saveArrow() { save(asArrow: true) }
    @objc func saveTheme() { save(asArrow: false) }

    private func save(asArrow: Bool) {
        guard let theme else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = String(theme.name.prefix(45)) +
            (asArrow ? "-\(theme.current.role.label)-箭头" : "") + ".cape"
        panel.allowedContentTypes = [UTType(filenameExtension: "cape") ?? .data]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try theme.cape(asArrow: asArrow).write(to: url, options: .atomic)
            let kind = asArrow || theme.isPNG ? "箭头" : "整套主题"
            status("已导出\(kind)「\(url.lastPathComponent)」。尚未更改系统指针。")
        } catch {
            status("导出失败：\(error.localizedDescription)", failed: true)
        }
    }
}

let app = NSApplication.shared
let studio = Studio()
app.delegate = studio
if smoke {
    studio.window.displayIfNeeded()
    precondition(studio.window.contentView?.subviews.contains(studio.board) == true)
    exit(0)
}
app.setActivationPolicy(.regular)
studio.window.center()
studio.window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
app.run()
