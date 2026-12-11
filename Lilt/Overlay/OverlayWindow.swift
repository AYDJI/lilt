import AppKit

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

enum OverlayLevel {
    static func level(for presentation: PresentationMode) -> NSWindow.Level {
        switch presentation {
        case .floating:
            return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)))
        case .desktop:
            // Above the desktop/wallpaper, below normal application windows.
            let desktop = Int(CGWindowLevelForKey(.desktopWindow))
            return NSWindow.Level(rawValue: desktop + 1)
        }
    }
}
