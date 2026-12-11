import AppKit
import Combine
import QuartzCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: AppSettings {
        didSet { persistSettings(oldValue: oldValue) }
    }
    @Published private(set) var snapshot: NowPlayingSnapshot = .empty
    @Published private(set) var timeline: LyricsTimeline = .empty
    @Published private(set) var lyricsState: LyricsLoadState = .idle
    @Published private(set) var artwork: NSImage?
    @Published private(set) var artworkPalette: ArtworkPalette = .neutral
    @Published private(set) var statusMessage: String = "Play a song in Apple Music or Spotify."
    @Published var isPreviewingDemo = false
    @Published private(set) var displayTick: Int = 0

    private let monitor = NowPlayingMonitor()
    private var lyricsTask: Task<Void, Never>?
    private var currentTrackID: String?
    private var didStart = false
    private var displayTimer: Timer?

    let overlayController = OverlayWindowController()

    init(settings: AppSettings = .load()) {
        self.settings = settings
        self.monitor.onChange = { [weak self] snapshot in
            Task { @MainActor in
                self?.handle(snapshot: snapshot)
            }
        }
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        overlayController.install(model: self)
        applyAppearance()
        syncLaunchAtLoginState()
        startDisplayTimer()
        // Start monitor; overlay windows are created lazily when needed.
        monitor.start()
    }

    private func startDisplayTimer() {
        displayTimer?.invalidate()
        displayTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                guard self.isPlaying || self.isPreviewingDemo else { return }
                self.displayTick &+= 1
            }
        }
    }

    // MARK: - Derived state

    var activeTrack: Track? {
        isPreviewingDemo ? DemoContent.track : snapshot.track
    }

    var activeTimeline: LyricsTimeline {
        if isPreviewingDemo { return DemoContent.timeline }
        return timeline
    }

    var activeLyricsState: LyricsLoadState {
        if isPreviewingDemo { return .ready }
        return lyricsState
    }

    var activeArtwork: NSImage? {
        if isPreviewingDemo { return DemoContent.artwork }
        return artwork ?? (snapshot.track == nil ? nil : nil)
    }

    var activeSourceName: String {
        if isPreviewingDemo { return "Demo" }
        return snapshot.source?.name ?? "Now Playing"
    }

    var isPlaying: Bool {
        if isPreviewingDemo { return true }
        return snapshot.isPlaying
    }

    var canShowOverlay: Bool {
        settings.overlayEnabled
    }

    /// Current playback position in seconds, including local interpolation so
    /// lyrics move smoothly between monitor polls.
    var displayPosition: TimeInterval {
        if isPreviewingDemo {
            return DemoContent.previewPosition
        }
        let base = snapshot.elapsed
        guard snapshot.isPlaying else { return base + settings.timingOffset }
        let delta = max(0, CACurrentMediaTime() - snapshot.capturedAtHostTime)
        let advanced = base + delta * max(0, snapshot.rate)
        if let duration = snapshot.track?.duration, duration > 0 {
            return min(duration, max(0, advanced + settings.timingOffset))
        }
        return max(0, advanced + settings.timingOffset)
    }

    var displayDuration: TimeInterval {
        if isPreviewingDemo { return DemoContent.track.duration }
        return snapshot.track?.duration ?? 0
    }

    var progress: Double {
        let duration = displayDuration
        guard duration > 0 else { return 0 }
        return min(1, max(0, displayPosition / duration))
    }

    var hasLiveLyrics: Bool {
        !activeTimeline.isEmpty || activeTimeline.isInstrumental
    }

    var overlayShouldBeVisible: Bool {
        guard settings.overlayEnabled else { return false }
        guard let track = activeTrack, track.hasUsableMetadata else { return false }
        if settings.hideWhenPaused && !isPlaying { return false }
        if settings.hideWhenNoLyrics {
            switch activeLyricsState {
            case .ready, .instrumental, .loading:
                return true
            default:
                return isPreviewingDemo
            }
        }
        return true
    }

    var menuBarLabel: String {
        guard let track = activeTrack else { return "Lilt" }
        return "\(track.displayTitle) — \(track.displayArtist)"
    }

    // MARK: - Actions

    func toggleOverlay() {
        settings.overlayEnabled.toggle()
    }

    func toggleClickThrough() {
        settings.clickThrough.toggle()
    }

    func cyclePreset() {
        let all = AnimationPreset.allCases
        guard let index = all.firstIndex(of: settings.animationPreset) else { return }
        let next = all[(index + 1) % all.count]
        settings.animationPreset = next
    }

    func applyTheme(_ theme: LyricTheme) {
        theme.apply(to: &settings)
    }

    func useCustomTheme() {
        settings.themeID = "custom"
    }

    func refreshNowPlaying() {
        monitor.refreshNow()
    }

    func clearLyricsCache() {
        LyricsCache.shared.clear()
        if let track = activeTrack {
            resolveLyrics(for: track, force: true)
        }
        statusMessage = "Lyrics cache cleared."
    }

    func nudgeTiming(by delta: TimeInterval) {
        settings.timingOffset = (settings.timingOffset + delta).clamped(to: -10...10)
    }

    func setDemoPreview(_ enabled: Bool) {
        isPreviewingDemo = enabled
        if enabled {
            artwork = DemoContent.artwork
            artworkPalette = ArtworkColorExtractor.palette(from: DemoContent.artwork)
            statusMessage = "Previewing a demo lyric."
        } else {
            artwork = snapshot.artwork
            artworkPalette = ArtworkColorExtractor.palette(from: snapshot.artwork)
            statusMessage = snapshot.track == nil ? "Play a song in Apple Music or Spotify." : statusMessage
        }
        overlayController.update()
    }

    // MARK: - Snapshot handling

    private func handle(snapshot: NowPlayingSnapshot) {
        let previousTrackID = currentTrackID
        self.snapshot = snapshot
        let track = snapshot.track

        if let artwork = snapshot.artwork {
            self.artwork = artwork
            self.artworkPalette = ArtworkColorExtractor.palette(from: artwork)
        } else if track?.id != previousTrackID {
            self.artwork = nil
            self.artworkPalette = .neutral
        }

        guard let track else {
            currentTrackID = nil
            timeline = .empty
            lyricsState = .idle
            statusMessage = "Play a song in Apple Music or Spotify."
            overlayController.update()
            return
        }

        if track.id != previousTrackID {
            currentTrackID = track.id
            isPreviewingDemo = false
            statusMessage = "Listening to \(track.displayTitle)."
            resolveLyrics(for: track, force: false)
        } else if lyricsState == .idle {
            resolveLyrics(for: track, force: false)
        }

        overlayController.update()
    }

    private func resolveLyrics(for track: Track, force: Bool) {
        lyricsTask?.cancel()

        // Keep showing the previous lyrics until the new ones are ready to avoid
        // a jarring flash when tracks change quickly.
        lyricsState = .loading
        if force || timeline.isEmpty {
            statusMessage = "Finding lyrics for \(track.displayTitle)…"
        }

        lyricsTask = Task { [weak self] in
            let cached = await LyricsProvider.shared.cachedPayload(for: track)
            if let cached {
                await MainActor.run {
                    guard let self, self.currentTrackID == track.id else { return }
                    self.timeline = cached.timeline
                    self.lyricsState = cached.timeline.isInstrumental ? .instrumental : .ready
                    self.statusMessage = cached.timeline.isInstrumental
                        ? "This track is marked as instrumental."
                        : "Lyrics from \(cached.sourceLabel)."
                    self.overlayController.update()
                }
            }

            let result = await LyricsProvider.shared.lyrics(for: track)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.currentTrackID == track.id else { return }
                if let payload = result.payload {
                    self.timeline = payload.timeline
                    self.lyricsState = result.state
                    switch result.state {
                    case .instrumental:
                        self.statusMessage = "This track is marked as instrumental."
                    case .ready:
                        self.statusMessage = payload.isCached
                            ? "Lyrics from \(payload.sourceLabel) (cached)."
                            : "Lyrics from \(payload.sourceLabel)."
                    default:
                        self.statusMessage = result.state.label
                    }
                } else {
                    if self.timeline.isEmpty {
                        self.timeline = .empty
                    }
                    self.lyricsState = result.state
                    if case .unavailable(let message) = result.state {
                        self.statusMessage = message
                    } else if case .failed(let message) = result.state {
                        self.statusMessage = message
                    }
                }
                self.overlayController.update()
            }
        }
    }

    // MARK: - Settings

    private func persistSettings(oldValue: AppSettings) {
        settings.save()
        if oldValue.launchAtLogin != settings.launchAtLogin {
            let ok = LaunchAtLoginManager.setEnabled(settings.launchAtLogin)
            if !ok {
                settings.launchAtLogin = LaunchAtLoginManager.isEnabled()
            }
        }
        if oldValue.appAppearance != settings.appAppearance {
            applyAppearance()
        }

        let structural = oldValue.presentation != settings.presentation
            || oldValue.displaySelection != settings.displaySelection
        let frameAffecting = oldValue.overlayWidth != settings.overlayWidth
            || oldValue.fontSize != settings.fontSize
            || oldValue.positionX != settings.positionX
            || oldValue.positionY != settings.positionY
        let behavior = oldValue.overlayEnabled != settings.overlayEnabled
            || oldValue.clickThrough != settings.clickThrough
            || oldValue.hideWhenPaused != settings.hideWhenPaused
            || oldValue.hideWhenNoLyrics != settings.hideWhenNoLyrics

        if structural {
            overlayController.update()
        } else if frameAffecting || behavior {
            overlayController.updateVisuals()
        }
        // Pure visual/style changes are picked up by SwiftUI bindings.
    }

    private func applyAppearance() {
        switch settings.appAppearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func syncLaunchAtLoginState() {
        // Read-only sync; avoid writing settings during startup to prevent
        // didSet side effects and SwiftUI update loops.
        _ = LaunchAtLoginManager.isEnabled()
    }
}
