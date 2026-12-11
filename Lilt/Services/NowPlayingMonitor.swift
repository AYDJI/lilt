import AppKit
import Foundation
import QuartzCore

/// Observes the system-wide Now Playing state using the private MediaRemote
/// framework, with AppleScript fallbacks for Apple Music and Spotify. The
/// monitor exposes a stable snapshot and never transmits any data off-device.
final class NowPlayingMonitor: NSObject {
    var onChange: ((NowPlayingSnapshot) -> Void)?

    private let queue = DispatchQueue(label: "app.lilt.nowplaying", qos: .userInitiated)
    private var timer: DispatchSourceTimer?
    private var lastSnapshot = NowPlayingSnapshot.empty
    private var lastTrackID: String?

    // MediaRemote function pointers.
    private var mediaRemoteHandle: UnsafeMutableRawPointer?
    private var getNowPlayingInfo: MRGetNowPlayingInfo?
    private var getIsPlaying: MRGetIsPlaying?
    private var getNowPlayingClient: MRGetNowPlayingClient?
    private var registerForNotifications: MRRegister?
    private var unregisterForNotifications: MRUnregister?

    private typealias MRGetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping (CFDictionary?) -> Void) -> Void
    private typealias MRGetIsPlaying = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void
    private typealias MRGetNowPlayingClient = @convention(c) (DispatchQueue, @escaping (AnyObject?) -> Void) -> Void
    private typealias MRRegister = @convention(c) (DispatchQueue) -> Void
    private typealias MRUnregister = @convention(c) () -> Void

    private let musicBundle = "com.apple.Music"
    private let spotifyBundle = "com.spotify.client"

    override init() {
        super.init()
        loadMediaRemote()
    }

    deinit {
        stop()
        if let handle = mediaRemoteHandle {
            dlclose(handle)
        }
    }

    func start() {
        stop()
        registerNotificationsIfPossible()
        poll(force: true)
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 1.0, repeating: 1.0, leeway: .milliseconds(250))
        timer.setEventHandler { [weak self] in
            self?.poll(force: false)
        }
        timer.resume()
        self.timer = timer

        // A lightweight wake hook catches track changes between polls.
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    func stop() {
        timer?.cancel()
        timer = nil
        unregisterNotificationsIfPossible()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    func refreshNow() {
        queue.async { [weak self] in self?.poll(force: true) }
    }

    // MARK: - MediaRemote

    private func loadMediaRemote() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        guard let handle = dlopen(path, RTLD_NOW) else {
            let message = String(cString: dlerror())
            Log.nowPlaying.warning("MediaRemote unavailable: \(message, privacy: .public)")
            return
        }
        mediaRemoteHandle = handle

        if let symbol = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
            getNowPlayingInfo = unsafeBitCast(symbol, to: MRGetNowPlayingInfo.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") {
            getIsPlaying = unsafeBitCast(symbol, to: MRGetIsPlaying.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteGetNowPlayingClient") {
            getNowPlayingClient = unsafeBitCast(symbol, to: MRGetNowPlayingClient.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") {
            registerForNotifications = unsafeBitCast(symbol, to: MRRegister.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteUnregisterForNowPlayingNotifications") {
            unregisterForNotifications = unsafeBitCast(symbol, to: MRUnregister.self)
        }
    }

    private func registerNotificationsIfPossible() {
        guard let registerForNotifications else { return }
        registerForNotifications(queue)
        let center = DistributedNotificationCenter.default()
        let names = [
            "com.apple.MediaRemote.nowPlayingApplicationDidChange",
            "com.apple.MediaRemote.nowPlayingInfoDidChange",
            "com.apple.MediaRemote.nowPlayingApplicationIsPlayingDidChange"
        ]
        for name in names {
            center.addObserver(self, selector: #selector(handleDistributedNotification(_:)),
                               name: Notification.Name(name), object: nil)
        }
    }

    private func unregisterNotificationsIfPossible() {
        unregisterForNotifications?()
        let center = DistributedNotificationCenter.default()
        let names = [
            "com.apple.MediaRemote.nowPlayingApplicationDidChange",
            "com.apple.MediaRemote.nowPlayingInfoDidChange",
            "com.apple.MediaRemote.nowPlayingApplicationIsPlayingDidChange"
        ]
        for name in names {
            center.removeObserver(self, name: Notification.Name(name), object: nil)
        }
    }

    @objc private func handleDistributedNotification(_ notification: Notification) {
        queue.async { [weak self] in self?.poll(force: true) }
    }

    @objc private func handleWake() {
        queue.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.poll(force: true) }
    }

    // MARK: - Polling

    private func poll(force: Bool) {
        let captureTime = CACurrentMediaTime()
        var snapshot = fetchMediaRemoteSnapshot(captureTime: captureTime)

        // If MediaRemote didn't tell us who's playing, prefer a direct app read
        // for Music/Spotify when they are running. This also gives us a more
        // precise position than a periodic poll alone.
        if snapshot.track == nil || snapshot.source == nil {
            if let fallback = fetchAppleScriptFallback(preferred: nil) {
                snapshot = merge(primary: snapshot, fallback: fallback, captureTime: captureTime)
            }
        } else if let bundle = snapshot.source?.bundleIdentifier,
                  bundle == musicBundle || bundle == spotifyBundle {
            // Use the app's own position when available; it's less jittery.
            if let precise = fetchAppleScriptFallback(preferred: bundle) {
                snapshot = merge(primary: snapshot, fallback: precise, captureTime: captureTime)
            }
        }

        // No track means nothing useful to show.
        if snapshot.track?.hasUsableMetadata != true {
            snapshot.track = nil
            snapshot.isPlaying = false
            snapshot.elapsed = 0
            snapshot.rate = 0
        }

        let trackID = snapshot.track?.id
        let changedTrack = trackID != lastTrackID
        let changedPlayState = snapshot.isPlaying != lastSnapshot.isPlaying
        let elapsedJump = abs(effectiveElapsed(snapshot) - effectiveElapsed(lastSnapshot)) > 2.0
        let becameEmpty = snapshot.track == nil && lastSnapshot.track != nil

        if force || changedTrack || changedPlayState || elapsedJump || becameEmpty {
            lastTrackID = trackID
            lastSnapshot = snapshot
            DispatchQueue.main.async { [weak self] in
                self?.onChange?(snapshot)
            }
        } else {
            // Keep the latest elapsed baseline even when we don't emit.
            lastSnapshot = snapshot
        }
    }

    private func effectiveElapsed(_ snapshot: NowPlayingSnapshot) -> TimeInterval {
        guard snapshot.isPlaying else { return snapshot.elapsed }
        let delta = max(0, CACurrentMediaTime() - snapshot.capturedAtHostTime)
        return snapshot.elapsed + delta * max(0, snapshot.rate)
    }

    private func merge(primary: NowPlayingSnapshot, fallback: NowPlayingSnapshot, captureTime: CFTimeInterval) -> NowPlayingSnapshot {
        var result = primary
        if result.track == nil { result.track = fallback.track }
        if let primaryTrack = result.track, let fallbackTrack = fallback.track {
            // Prefer richer metadata.
            var merged = primaryTrack
            if merged.artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { merged.artist = fallbackTrack.artist }
            if merged.album.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { merged.album = fallbackTrack.album }
            if merged.duration <= 0 { merged.duration = fallbackTrack.duration }
            result.track = merged
        }
        if result.source == nil || result.source?.bundleIdentifier == nil {
            result.source = fallback.source
        }
        // Prefer app-script position for Music/Spotify; it is exact.
        if fallback.track != nil, let bundle = fallback.source?.bundleIdentifier,
           bundle == musicBundle || bundle == spotifyBundle {
            result.elapsed = fallback.elapsed
            result.isPlaying = fallback.isPlaying
            result.rate = fallback.rate
            result.capturedAtHostTime = captureTime
        }
        if result.artwork == nil { result.artwork = fallback.artwork }
        if result.artworkIdentifier == nil { result.artworkIdentifier = fallback.artworkIdentifier }
        return result
    }

    private func fetchMediaRemoteSnapshot(captureTime: CFTimeInterval) -> NowPlayingSnapshot {
        var info: [String: Any] = [:]
        var isPlaying = false
        var source: PlaybackSource?

        let group = DispatchGroup()

        if let getNowPlayingInfo {
            group.enter()
            getNowPlayingInfo(queue) { dict in
                if let dict = dict as? [String: Any] {
                    info = dict
                }
                group.leave()
            }
        }

        if let getIsPlaying {
            group.enter()
            getIsPlaying(queue) { value in
                isPlaying = value
                group.leave()
            }
        }

        if let getNowPlayingClient {
            group.enter()
            getNowPlayingClient(queue) { client in
                if let client {
                    source = self.source(from: client)
                }
                group.leave()
            }
        }

        _ = group.wait(timeout: .now() + 0.8)

        guard !info.isEmpty else {
            // We may still know play state; keep it but no track.
            return NowPlayingSnapshot(track: nil, isPlaying: isPlaying, elapsed: 0,
                                      rate: isPlaying ? 1 : 0, source: source,
                                      artwork: nil, artworkIdentifier: nil,
                                      capturedAtHostTime: captureTime)
        }

        let title = (info["kMRMediaRemoteNowPlayingInfoTitle"] as? String) ?? ""
        let artist = (info["kMRMediaRemoteNowPlayingInfoArtist"] as? String) ?? ""
        let album = (info["kMRMediaRemoteNowPlayingInfoAlbum"] as? String) ?? ""
        let duration = Self.double(from: info["kMRMediaRemoteNowPlayingInfoDuration"])
        let elapsed = Self.double(from: info["kMRMediaRemoteNowPlayingInfoElapsedTime"])
        let rate = Self.double(from: info["kMRMediaRemoteNowPlayingInfoPlaybackRate"], fallback: isPlaying ? 1 : 0)
        let artworkID = info["kMRMediaRemoteNowPlayingInfoArtworkIdentifier"].map { "\($0)" }
            ?? info["kMRMediaRemoteNowPlayingInfoContentItemIdentifier"].map { "\($0)" }

        var artwork: NSImage?
        if let data = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data {
            artwork = NSImage(data: data)
        }

        let track = Track(title: title, artist: artist, album: album, duration: duration, artworkIdentifier: artworkID)
        return NowPlayingSnapshot(
            track: track.hasUsableMetadata ? track : nil,
            isPlaying: isPlaying || rate > 0.01,
            elapsed: max(0, elapsed),
            rate: rate,
            source: source,
            artwork: artwork,
            artworkIdentifier: artworkID,
            capturedAtHostTime: captureTime
        )
    }

    private func source(from client: AnyObject) -> PlaybackSource? {
        guard let object = client as? NSObject else { return nil }
        let bundle = (object.value(forKey: "bundleIdentifier") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = (object.value(forKey: "parentApplicationBundleIdentifier") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let display = (object.value(forKey: "displayName") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let resolvedBundle = [parent, bundle].compactMap { (value: String?) -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }.first

        let name: String
        if let resolvedBundle, let appName = appName(for: resolvedBundle) {
            name = appName
        } else if let display, !display.isEmpty {
            name = display
        } else if let resolvedBundle {
            name = resolvedBundle
        } else {
            return nil
        }

        return PlaybackSource(name: name, bundleIdentifier: resolvedBundle)
    }

    private func appName(for bundleIdentifier: String) -> String? {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return nil
    }

    private static func double(from value: Any?, fallback: Double = 0) -> Double {
        switch value {
        case let number as NSNumber:
            return number.doubleValue
        case let string as String:
            return Double(string) ?? fallback
        default:
            return fallback
        }
    }

    // MARK: - AppleScript fallback (Music / Spotify)

    private func fetchAppleScriptFallback(preferred: String?) -> NowPlayingSnapshot? {
        let candidates: [String]
        if let preferred {
            candidates = [preferred]
        } else {
            var list: [String] = []
            if isRunning(bundleIdentifier: musicBundle) { list.append(musicBundle) }
            if isRunning(bundleIdentifier: spotifyBundle) { list.append(spotifyBundle) }
            candidates = list
        }

        for bundle in candidates {
            if let snapshot = fetchScriptSnapshot(bundleIdentifier: bundle) {
                return snapshot
            }
        }
        return nil
    }

    private func isRunning(bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private func fetchScriptSnapshot(bundleIdentifier: String) -> NowPlayingSnapshot? {
        let source = """
        tell application id "\(bundleIdentifier)"
            if it is not running then return "NOTRUNNING"
            set playerState to player state as text
            if playerState is "stopped" then return "STOPPED"
            set trackName to name of current track
            set trackArtist to artist of current track
            set trackAlbum to album of current track
            set trackDuration to duration of current track
            set trackPosition to player position
            return playerState & "\n" & trackName & "\n" & trackArtist & "\n" & trackAlbum & "\n" & (trackDuration as text) & "\n" & (trackPosition as text)
        end tell
        """
        guard let result = runAppleScript(source) else { return nil }
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "NOTRUNNING" || trimmed == "STOPPED" || trimmed.isEmpty {
            return nil
        }
        let lines = result.components(separatedBy: "\n")
        guard lines.count >= 6 else { return nil }
        let state = lines[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let title = lines[1]
        let artist = lines[2]
        let album = lines[3]
        var duration = Double(lines[4].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        var elapsed = Double(lines[5].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0

        // Spotify reports duration in milliseconds.
        if bundleIdentifier == spotifyBundle, duration > 1000 {
            duration /= 1000
        }

        let isPlaying = state == "playing"
        let track = Track(title: title, artist: artist, album: album, duration: max(0, duration), artworkIdentifier: nil)
        guard track.hasUsableMetadata else { return nil }

        return NowPlayingSnapshot(
            track: track,
            isPlaying: isPlaying,
            elapsed: max(0, elapsed),
            rate: isPlaying ? 1 : 0,
            source: PlaybackSource(name: appName(for: bundleIdentifier) ?? bundleIdentifier,
                                   bundleIdentifier: bundleIdentifier,
                                   viaFallback: true),
            artwork: nil,
            artworkIdentifier: nil,
            capturedAtHostTime: CACurrentMediaTime()
        )
    }

    private func runAppleScript(_ source: String) -> String? {
        var error: NSDictionary?
        let script = NSAppleScript(source: source)
        let descriptor = script?.executeAndReturnError(&error)
        if error != nil { return nil }
        return descriptor?.stringValue
    }
}
