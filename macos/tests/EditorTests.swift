import Foundation

// Exercises exactly the editor state used by AppKit, without creating an application.
@main
struct EditorTests {
    static func main() throws {
        var theme = try Theme(url: URL(fileURLWithPath: CommandLine.arguments[1]))
        precondition(theme.styleNames.count > 3 && theme.entries.count == 15)
        theme.selectRole(1)
        let initial = theme.current.hotspot
        precondition(initial == CGPoint(x: 1, y: 46))
        let point = CGPoint(x: 43, y: 7)
        theme.setHotspot(point)
        theme.selectRole(0)
        precondition(theme.current.hotspot == CGPoint(x: 0, y: 47))
        theme.selectRole(1)
        precondition(theme.current.hotspot == point)
        try theme.selectStyle(1)
        precondition(theme.current.hotspot == initial)
        theme.setHotspot(CGPoint(x: 9, y: 9))
        try theme.selectStyle(0)
        precondition(theme.current.hotspot == point)
        for index in 2..<theme.styleNames.count {
            do {
                try theme.selectStyle(index)
                fatalError("Corrupt style \(index) replaced a valid style")
            } catch {
                precondition(theme.styleIndex == 0 && theme.current.hotspot == point)
            }
        }
        let folder = URL(fileURLWithPath: CommandLine.arguments[2])
        func write(_ name: String, asArrow: Bool = true) throws {
            try theme.cape(asArrow: asArrow).write(to: folder.appendingPathComponent(name))
        }
        try write("animated.cape")
        try write("edited.cape", asArrow: false)
        theme.restoreHotspot()
        precondition(theme.current.hotspot == initial)
        try theme.selectStyle(1)
        precondition(theme.current.hotspot == CGPoint(x: 9, y: 9))
        theme.selectRole(6)
        try write("pen.cape")
        theme.selectRole(13)
        try write("up.cape")
    }
}
