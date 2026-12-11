import Foundation

struct LRCLIBRecord: Decodable {
    let id: Int?
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: Double?
    let instrumental: Bool?
    let plainLyrics: String?
    let syncedLyrics: String?
}

enum LRCLIBClientError: LocalizedError {
    case badURL
    case http(Int)
    case decoding
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "The lyrics service URL was invalid."
        case .http(let code): return "The lyrics service returned HTTP \(code)."
        case .decoding: return "The lyrics service response could not be read."
        case .transport(let message): return message
        }
    }
}

final class LRCLIBClient {
    static let shared = LRCLIBClient()

    private let baseURL = URL(string: "https://lrclib.net")!
    private let session: URLSession
    private let decoder = JSONDecoder()

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchBestMatch(for track: Track) async throws -> LRCLIBRecord? {
        // 1) Exact lookup by signature. Best when duration is known.
        if track.duration > 1 {
            do {
                if let exact = try await get(trackName: track.title, artistName: track.artist,
                                             albumName: track.album, duration: track.duration) {
                    if isUsable(exact) { return exact }
                }
            } catch {
                // Fall through to search. A 404/mismatch is normal.
                Log.lyrics.debug("LRCLIB /api/get miss: \(error.localizedDescription, privacy: .public)")
            }
        }

        // 2) Search by track + artist.
        let searchQueries = Self.searchQueries(for: track)
        for query in searchQueries {
            do {
                let results = try await search(query: query)
                if let match = bestMatch(for: track, in: results) {
                    return match
                }
            } catch {
                Log.lyrics.warning("LRCLIB search failed: \(error.localizedDescription, privacy: .public)")
            }
        }

        // 3) Last attempt: loose query.
        let loose = "\(track.title) \(track.artist)".trimmingCharacters(in: .whitespacesAndNewlines)
        guard !loose.isEmpty else { return nil }
        let results = try await search(query: LRCLIBSearchQuery(q: loose, trackName: nil, artistName: nil, albumName: nil))
        return bestMatch(for: track, in: results)
    }

    private func get(trackName: String, artistName: String, albumName: String, duration: TimeInterval) async throws -> LRCLIBRecord? {
        var components = URLComponents(url: baseURL.appendingPathComponent("api/get"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artistName),
            URLQueryItem(name: "album_name", value: albumName),
            URLQueryItem(name: "duration", value: String(Int(duration.rounded())))
        ]
        guard let url = components?.url else { throw LRCLIBClientError.badURL }

        let data = try await performRequest(url: url)
        if data.isEmpty { return nil }
        do {
            let record = try decoder.decode(LRCLIBRecord.self, from: data)
            return record
        } catch {
            // LRCLIB can return an error object with 404; treat as no match.
            if let errorObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               errorObject["code"] as? Int == 404 {
                return nil
            }
            throw LRCLIBClientError.decoding
        }
    }

    private func search(query: LRCLIBSearchQuery) async throws -> [LRCLIBRecord] {
        var components = URLComponents(url: baseURL.appendingPathComponent("api/search"), resolvingAgainstBaseURL: false)
        var items: [URLQueryItem] = []
        if let q = query.q { items.append(URLQueryItem(name: "q", value: q)) }
        if let trackName = query.trackName { items.append(URLQueryItem(name: "track_name", value: trackName)) }
        if let artistName = query.artistName { items.append(URLQueryItem(name: "artist_name", value: artistName)) }
        if let albumName = query.albumName { items.append(URLQueryItem(name: "album_name", value: albumName)) }
        components?.queryItems = items
        guard let url = components?.url else { throw LRCLIBClientError.badURL }

        let data = try await performRequest(url: url)
        if data.isEmpty { return [] }
        do {
            return try decoder.decode([LRCLIBRecord].self, from: data)
        } catch {
            // A single object can be returned in some edge cases.
            if let single = try? decoder.decode(LRCLIBRecord.self, from: data) {
                return [single]
            }
            throw LRCLIBClientError.decoding
        }
    }

    private func performRequest(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("Lilt/1.0 (https://github.com/lilt-app/lilt)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LRCLIBClientError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw LRCLIBClientError.transport("The server response was not HTTP.")
        }
        switch http.statusCode {
        case 200:
            return data
        case 404:
            return Data()
        default:
            throw LRCLIBClientError.http(http.statusCode)
        }
    }

    private func isUsable(_ record: LRCLIBRecord) -> Bool {
        if record.instrumental == true { return true }
        let hasSynced = !(record.syncedLyrics?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let hasPlain = !(record.plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        return hasSynced || hasPlain
    }

    private func bestMatch(for track: Track, in records: [LRCLIBRecord]) -> LRCLIBRecord? {
        let targetTitle = LyricsCache.normalize(track.title)
        let targetArtist = LyricsCache.normalize(track.artist)
        let targetAlbum = LyricsCache.normalize(track.album)
        let targetDuration = track.duration

        let scored = records.compactMap { record -> (LRCLIBRecord, Int)? in
            guard isUsable(record) else { return nil }
            let title = LyricsCache.normalize(record.trackName ?? "")
            let artist = LyricsCache.normalize(record.artistName ?? "")
            let album = LyricsCache.normalize(record.albumName ?? "")

            var score = 0
            if !targetTitle.isEmpty {
                if title == targetTitle { score += 120 }
                else if title.contains(targetTitle) || targetTitle.contains(title) { score += 60 }
                else { return nil }
            }
            if !targetArtist.isEmpty {
                if artist == targetArtist { score += 90 }
                else if artist.contains(targetArtist) || targetArtist.contains(artist) { score += 40 }
                else { score -= 20 }
            }
            if !targetAlbum.isEmpty {
                if album == targetAlbum { score += 25 }
                else if album.contains(targetAlbum) || targetAlbum.contains(album) { score += 10 }
            }
            if targetDuration > 1, let duration = record.duration {
                let delta = abs(duration - targetDuration)
                if delta <= 2 { score += 60 }
                else if delta <= 5 { score += 35 }
                else if delta <= 12 { score += 10 }
                else { score -= 25 }
            }
            if record.syncedLyrics?.isEmpty == false { score += 35 }
            if record.plainLyrics?.isEmpty == false { score += 10 }
            if record.instrumental == true { score += 5 }

            // Reject obviously wrong matches.
            if score < 80 { return nil }
            return (record, score)
        }

        return scored.max(by: { $0.1 < $1.1 })?.0
    }

    private static func searchQueries(for track: Track) -> [LRCLIBSearchQuery] {
        let title = clean(track.title)
        let artist = clean(track.artist)
        let album = clean(track.album)

        var queries: [LRCLIBSearchQuery] = []
        if !title.isEmpty, !artist.isEmpty {
            queries.append(LRCLIBSearchQuery(q: nil, trackName: title, artistName: artist, albumName: album.isEmpty ? nil : album))
            queries.append(LRCLIBSearchQuery(q: nil, trackName: title, artistName: artist, albumName: nil))
        }
        if !title.isEmpty, !artist.isEmpty {
            queries.append(LRCLIBSearchQuery(q: "\(title) \(artist)", trackName: nil, artistName: nil, albumName: nil))
        }
        if !title.isEmpty {
            queries.append(LRCLIBSearchQuery(q: title, trackName: nil, artistName: nil, albumName: nil))
        }

        // Deduplicate.
        var seen = Set<String>()
        return queries.filter { query in
            let key = [query.q, query.trackName, query.artistName, query.albumName].compactMap { $0 }.joined(separator: "|")
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private static func clean(_ value: String) -> String {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // Remove common noise like "(feat. ...)" / "- Remastered 2011" for search.
        let patterns = [
            #"\s*[\(\[][^)\]]*(feat\.|featuring|remaster|live|version|edit|mix|mono|stereo)[^)\]]*[\)\]]"#,
            #"\s*-\s*(remaster(ed)?[^-]*)$"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(text.startIndex..<text.endIndex, in: text)
                text = regex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct LRCLIBSearchQuery {
        var q: String?
        var trackName: String?
        var artistName: String?
        var albumName: String?
    }
}
