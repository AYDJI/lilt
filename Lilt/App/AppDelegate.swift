import AppKit

/// Lilt is a desktop app: closing the settings window must leave the lyrics
/// running on the desktop.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !TerminationGate.shared.allowsTermination else { return .terminateNow }
        // Some window managers send a Quit AppleEvent when the last window closes.
        // Closing the settings window should never take the desktop lyrics down.
        if let event = NSAppleEventManager.shared().currentAppleEvent {
            let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value ?? -1
            let senderBundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
            if senderBundle == "com.vorssaint.utils" {
                return .terminateCancel
            }
        }
        return .terminateNow
    }
}

final class TerminationGate {
    static let shared = TerminationGate()
    private(set) var allowsTermination = false
    private init() {}
    func allow() { allowsTermination = true }
}
