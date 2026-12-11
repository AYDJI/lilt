import Foundation
import ServiceManagement

enum LaunchAtLoginManager {
    static var isSupported: Bool {
        if #available(macOS 13.0, *) { return true }
        return false
    }

    static func isEnabled() -> Bool {
        guard #available(macOS 13.0, *) else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        guard #available(macOS 13.0, *) else { return false }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            Log.settings.error("Launch at login failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
