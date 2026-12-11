import Foundation

enum LyricsLoadState: Equatable {
    case idle
    case loading
    case ready
    case instrumental
    case unavailable(String)
    case failed(String)

    var label: String {
        switch self {
        case .idle: return "Waiting for music"
        case .loading: return "Finding lyrics"
        case .ready: return "Lyrics ready"
        case .instrumental: return "Instrumental"
        case .unavailable: return "No lyrics found"
        case .failed: return "Couldn't load lyrics"
        }
    }
}

struct LyricsPayload: Equatable {
    var timeline: LyricsTimeline
    var sourceLabel: String
    var isCached: Bool
}

actor LyricsProvider {
    static let shared = LyricsProvider()

    private let cache: LyricsCache
    private let client: LRCLIBClient
    private var inFlight: [String: Task<LyricsPayload?, Never>] = [:]

    init(cache: LyricsCache = .shared, client: LRCLIBClient = .shared) {
        self.cache = cache
        self.client = client
    }

    func lyrics(for track: Track) async -> (payload: LyricsPayload?, state: LyricsLoadState) {
        let key = LyricsCache.cacheKey(for: track)
        if let existing = inFlight[key] {
            let payload = await existing.value
            return result(for: payload)
        }

        let task = Task<LyricsPayload?, Never> {
            // Cache first.
            if let cached = cache.record(for: track) {
                return payload(from: cached, track: track, isCached: true)
            }

            do {
                let record = try await client.fetchBestMatch(for: track)
                let cached = Self.makeCacheRecord(track: track, record: record)
                cache.store(cached, for: track)
                return payload(from: cached, track: track, isCached: false)
            } catch is CancellationError {
                return nil
            } catch {
                Log.lyrics.error("Lyrics fetch failed: \(error.localizedDescription, privacy: .public)")
                // Cache the miss briefly? No — keep misses transient so a network
                // blip doesn't hide lyrics forever. The in-memory in-flight guard
                // already prevents request storms.
                return nil
            }
        }

        inFlight[key] = task
        let payload = await task.value
        inFlight[key] = nil
        return result(for: payload)
    }

    func cachedPayload(for track: Track) -> LyricsPayload? {
        guard let record = cache.record(for: track) else { return nil }
        return payload(from: record, track: track, isCached: true)
    }

    private func result(for payload: LyricsPayload?) -> (LyricsPayload?, LyricsLoadState) {
        guard let payload else {
            return (nil, .unavailable("No matching lyrics were found on LRCLIB."))
        }
        if payload.timeline.isInstrumental {
            return (payload, .instrumental)
        }
        if payload.timeline.isEmpty {
            return (nil, .unavailable("No matching lyrics were found on LRCLIB."))
        }
        return (payload, .ready)
    }

    private func payload(from record: CachedLyricsRecord, track: Track, isCached: Bool) -> LyricsPayload? {
        if record.notFound {
            return nil
        }
        if record.instrumental {
            return LyricsPayload(
                timeline: LyricsTimelineBuilder.instrumental(duration: track.duration, sourceLabel: record.provider),
                sourceLabel: record.provider,
                isCached: isCached
            )
        }

        if let synced = record.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let parsed = LRCParser.parse(synced, duration: track.duration, sourceLabel: record.provider) {
            return LyricsPayload(timeline: parsed.timeline, sourceLabel: record.provider, isCached: isCached)
        }

        if let plain = record.plainLyrics, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let timeline = LyricsTimelineBuilder.fromPlainText(plain, duration: track.duration, sourceLabel: record.provider)
            return LyricsPayload(timeline: timeline, sourceLabel: record.provider, isCached: isCached)
        }

        if record.instrumental == false && record.syncedLyrics == nil && record.plainLyrics == nil {
            return nil
        }
        return nil
    }

    private static func makeCacheRecord(track: Track, record: LRCLIBRecord?) -> CachedLyricsRecord {
        guard let record else {
            return CachedLyricsRecord(
                trackID: track.id,
                title: track.title,
                artist: track.artist,
                album: track.album,
                duration: track.duration,
                syncedLyrics: nil,
                plainLyrics: nil,
                instrumental: false,
                provider: "LRCLIB",
                providerID: nil,
                fetchedAt: Date(),
                notFound: true
            )
        }
        return CachedLyricsRecord(
            trackID: track.id,
            title: track.title,
            artist: track.artist,
            album: track.album,
            duration: track.duration,
            syncedLyrics: record.syncedLyrics,
            plainLyrics: record.plainLyrics,
            instrumental: record.instrumental ?? false,
            provider: "LRCLIB",
            providerID: record.id,
            fetchedAt: Date(),
            notFound: false
        )
    }
}
