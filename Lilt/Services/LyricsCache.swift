import Foundation

/// A local, on-disk cache for lyrics. Nothing leaves the machine.
struct CachedLyricsRecord: Codable {
    var trackID: String
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var syncedLyrics: String?
    var plainLyrics: String?
    var instrumental: Bool
    var provider: String
    var providerID: Int?
    var fetchedAt: Date
    var notFound: Bool
}

final class LyricsCache {
    static let shared = LyricsCache()

    private let fileManager = FileManager.default
    private let rootURL: URL
    private let queue = DispatchQueue(label: "app.lilt.lyrics-cache", qos: .utility)
    private var memory: [String: CachedLyricsRecord] = [:]

    init(rootURL: URL? = nil) {
        if let rootURL {
            self.rootURL = rootURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
            self.rootURL = appSupport.appendingPathComponent("Lilt/LyricsCache", isDirectory: true)
        }
        try? fileManager.createDirectory(at: self.rootURL, withIntermediateDirectories: true)
    }

    func record(for track: Track) -> CachedLyricsRecord? {
        let key = Self.cacheKey(for: track)
        return queue.sync {
            if let value = memory[key] { return value }
            let url = fileURL(for: key)
            guard let data = try? Data(contentsOf: url) else { return nil }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let record = try? decoder.decode(CachedLyricsRecord.self, from: data) else { return nil }
            memory[key] = record
            return record
        }
    }

    func store(_ record: CachedLyricsRecord, for track: Track) {
        let key = Self.cacheKey(for: track)
        queue.async {
            self.memory[key] = record
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            guard let data = try? encoder.encode(record) else { return }
            let url = self.fileURL(for: key)
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                Log.lyrics.error("Cache write failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func clear() {
        queue.async {
            self.memory.removeAll()
            guard let files = try? self.fileManager.contentsOfDirectory(at: self.rootURL, includingPropertiesForKeys: nil) else {
                return
            }
            for file in files {
                try? self.fileManager.removeItem(at: file)
            }
        }
    }

    private func fileURL(for key: String) -> URL {
        rootURL.appendingPathComponent(key).appendingPathExtension("json")
    }

    static func cacheKey(for track: Track) -> String {
        let raw = [
            normalize(track.artist),
            normalize(track.title),
            String(Int(track.duration.rounded()))
        ].joined(separator: "|")
        return fnv1a64(raw)
    }

    static func normalize(_ string: String) -> String {
        string
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func fnv1a64(_ string: String) -> String {
        let prime: UInt64 = 1099511628211
        var hash: UInt64 = 14695981039346656037
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= prime
        }
        return String(hash, radix: 16)
    }
}
