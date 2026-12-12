import AppKit

/// Lilt is a desktop app: closing the settings window must leave the lyrics
/// running on the desktop. SwiftUI's default would terminate after the last
/// window closes; this keeps the process alive and lets the Dock icon bring the
/// settings back.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if TerminationGate.shared.allowsTermination {
            return .terminateNow
        }
        // Some window managers send a Quit AppleEvent as soon as an app's last
        // window goes away. Lilt's settings window only hides, so ignore that
        // particular quit while the desktop lyrics are still running.
        guard SettingsWindowGuard.shared.isSettingsWindowHidden else {
            return .terminateNow
        }
        if let event = NSAppleEventManager.shared().currentAppleEvent {
            let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value ?? -1
            let senderBundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
            if senderBundle == "com.vorssaint.utils" {
                return .terminateCancel
            }
        }
        return .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag else { return true }
        // Showing the existing hidden window is enough. Returning true here as
        // well would make SwiftUI's WindowGroup create a second settings window.
        SettingsWindowGuard.shared.show()
        return false
    }
}

final class TerminationGate {
    static let shared = TerminationGate()
    private(set) var allowsTermination = false

    private init() {}

    func allow() {
        allowsTermination = true
    }
}

/// Watches the settings window: closing it hides it instead of tearing down
/// the scene, and an external "quit on last window close" event can be ignored
/// while the desktop lyrics are still running.
final class SettingsWindowGuard: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowGuard()

    private(set) weak var settingsWindow: NSWindow?
    private weak var originalDelegate: NSWindowDelegate?

    var isSettingsWindowHidden: Bool {
        guard let settingsWindow else { return true }
        return !settingsWindow.isVisible
    }

    func install(on window: NSWindow) {
        if settingsWindow !== window {
            settingsWindow = window
        }
        guard window.delegate !== self else { return }
        originalDelegate = window.delegate
        window.delegate = self
    }

    func show() {
        guard let window = settingsWindow else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector)
            || (originalDelegate?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if originalDelegate?.responds(to: aSelector) == true {
            return originalDelegate
        }
        return super.forwardingTarget(for: aSelector)
    }
}
