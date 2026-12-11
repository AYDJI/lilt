import AppKit

extension NSScreen {
    var displayID: UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? UInt32
    }

    var displayName: String {
        localizedName
    }
}
