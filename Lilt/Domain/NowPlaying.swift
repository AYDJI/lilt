import AppKit
import Foundation

struct Track: Equatable, Identifiable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var artworkIdentifier: String?

    var id: String {
        [
            artist.lowercased().trimmingCharacters(in: .whitespacesAndNewlines),
            title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines),
            String(Int(duration.rounded()))
        ].joined(separator: "\u{1F}")
    }

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled" : title
    }

    var displayArtist: String {
        let trimmed = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown artist" : trimmed
    }

    var displayAlbum: String {
        let trimmed = album.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown album" : trimmed
    }

    var hasUsableMetadata: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct PlaybackSource: Equatable {
    var name: String
    var bundleIdentifier: String?
    var viaFallback: Bool = false

    static let unknown = PlaybackSource(name: "Now Playing", bundleIdentifier: nil)
}

struct NowPlayingSnapshot {
    var track: Track?
    var isPlaying: Bool
    var elapsed: TimeInterval
    var rate: Double
    var source: PlaybackSource?
    var artwork: NSImage?
    var artworkIdentifier: String?
    var capturedAtHostTime: CFTimeInterval

    static let empty = NowPlayingSnapshot(
        track: nil,
        isPlaying: false,
        elapsed: 0,
        rate: 0,
        source: nil,
        artwork: nil,
        artworkIdentifier: nil,
        capturedAtHostTime: 0
    )
}
