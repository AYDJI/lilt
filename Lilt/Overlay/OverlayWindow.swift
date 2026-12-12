import AppKit

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

enum OverlayLevel {
    /// Lilt always lives on the desktop: above the wallpaper and desktop icons,
    /// but below normal app windows. There is no floating/overlay mode.
    static let desktop: NSWindow.Level = {
        let icons = Int(CGWindowLevelForKey(.desktopIconWindow))
        return NSWindow.Level(rawValue: icons + 1)
    }()
}
