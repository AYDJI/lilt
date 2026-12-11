import Foundation
import OSLog

enum Log {
    static let app = Logger(subsystem: "app.lilt.Lilt", category: "app")
    static let nowPlaying = Logger(subsystem: "app.lilt.Lilt", category: "now-playing")
    static let lyrics = Logger(subsystem: "app.lilt.Lilt", category: "lyrics")
    static let overlay = Logger(subsystem: "app.lilt.Lilt", category: "overlay")
    static let settings = Logger(subsystem: "app.lilt.Lilt", category: "settings")
}
