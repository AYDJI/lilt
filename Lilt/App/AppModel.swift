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
    @Published private(set) var timeline: LyricsTimeline = .empty {
        didSet { posterWordsByLine.removeAll() }
    }
    @Published private(set) var lyricsState: LyricsLoadState = .idle
    @Published private(set) var artwork: NSImage?
    @Published private(set) var artworkPalette: ArtworkPalette = .neutral
    @Published private(set) var statusMessage: String = "Play a song in Apple Music or Spotify."
    @Published var isPreviewingDemo = false
    @Published private(set) var displayTick: Int = 0
    /// The Poster style does not need a 15 fps clock: words stay put once they
    /// land, and their entrance is a one-shot SwiftUI animation. This only
    /// changes when the active word (or line) changes.
    @Published private(set) var posterTick: Int = 0

    private let monitor = NowPlayingMonitor()
    private var lyricsTask: Task<Void, Never>?
    private var currentTrackID: String?
    private var didStart = false
    private var displayTimer: Timer?
    private var lastPosterKey: String?
    /// Standard (non-enhanced) LRC lines have no word timings, so the split is
    /// derived on demand. Keep one line's split around instead of rebuilding it
    /// on every 15 fps clock check.
    private var posterWordsByLine: [Int: [LyricWord]] = [:]
    private var overlayUpdateScheduled = false
    private var pendingStructuralOverlayUpdate = false
    private var saveWorkItem: DispatchWorkItem?

    let overlayController = OverlayWindowController()

    init(settings: AppSettings = .load()) {
        Typography.registerBundledFonts()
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
        monitor.start()
        if ProcessInfo.processInfo.arguments.contains("--demo") {
            setDemoPreview(true)
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.flushSettings()
            }
        }
    }

    func flushSettings() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        settings.save()
    }

    private func startDisplayTimer() {
        displayTimer?.invalidate()
        // A lightweight clock only runs while something is actually moving. It
        // is deliberately a published tick rather than a SwiftUI TimelineView:
        // the latter could re-enter view updates while AppKit panels were being
        // resized, which made the app unresponsive.
        displayTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                guard self.isPlaying || self.isPreviewingDemo else { return }
                self.advanceLyricClock()
            }
        }
    }

    /// Advances whichever clock the current preset needs. Text styles want a
    /// smooth 12 fps tick; Poster only needs one update per word.
    private func advanceLyricClock() {
        if settings.resolvedPreset.style.stackedWords {
            let position = displayPosition
            let key = posterKey(at: position)
            if key != lastPosterKey {
                lastPosterKey = key
                posterTick &+= 1
            }
        } else {
            displayTick &+= 1
        }
    }

    private func posterKey(at position: TimeInterval) -> String? {
        guard let line = activeTimeline.activeLine(at: position) else { return nil }
        let words: [LyricWord]
        if !line.words.isEmpty {
            words = line.words
        } else if let cached = posterWordsByLine[line.id] {
            words = cached
        } else {
            words = LyricsTimelineBuilder.standardWords(
                text: line.text,
                lineStart: line.start,
                singEnd: line.singEnd
            )
            posterWordsByLine[line.id] = words
        }
        guard !words.isEmpty else { return "\(line.id)-empty" }
        var active = 0
        for (index, word) in words.enumerated() where position + 0.001 >= word.start {
            active = index
        }
        return "\(line.id)-\(active)"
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
        var updated = settings
        theme.apply(to: &updated)
        settings = updated
    }

    /// Selecting a preset is a single settings mutation so SwiftUI only sees
    /// one change. The Poster preset suggests its lavender palette when the
    /// person has not chosen a different theme yet.
    func applyPreset(_ preset: AnimationPreset) {
        var updated = settings
        updated.animationPreset = preset
        if preset == .poster && updated.themeID == LyricTheme.ember.id {
            LyricTheme.lilac.apply(to: &updated)
        }
        settings = updated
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
        lastPosterKey = nil
        posterWordsByLine.removeAll()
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
        scheduleOverlayUpdate(structural: true)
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
            lastPosterKey = nil
            posterWordsByLine.removeAll()
            statusMessage = "Play a song in Apple Music or Spotify."
            scheduleOverlayUpdate(structural: true)
            return
        }

        if track.id != previousTrackID {
            currentTrackID = track.id
            // Keep an explicit demo preview alive; real track updates still
            // resolve in the background so lyrics are ready when demo is off.
            lastPosterKey = nil
            posterWordsByLine.removeAll()
            if !isPreviewingDemo {
                statusMessage = "Listening to \(track.displayTitle)."
            }
            resolveLyrics(for: track, force: false)
        } else if lyricsState == .idle {
            resolveLyrics(for: track, force: false)
        }

        scheduleOverlayUpdate(structural: false)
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
                    self.scheduleOverlayUpdate(structural: true)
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
                self.scheduleOverlayUpdate(structural: false)
            }
        }
    }

    // MARK: - Settings

    private func persistSettings(oldValue: AppSettings) {
        scheduleSettingsSave()

        if oldValue.launchAtLogin != settings.launchAtLogin {
            let ok = LaunchAtLoginManager.setEnabled(settings.launchAtLogin)
            if !ok {
                settings.launchAtLogin = LaunchAtLoginManager.isEnabled()
            }
        }
        if oldValue.appAppearance != settings.appAppearance {
            applyAppearance()
        }

        let structural = oldValue.displaySelection != settings.displaySelection
        let frameAffecting = oldValue.overlayWidth != settings.overlayWidth
            || oldValue.fontSize != settings.fontSize
            || oldValue.positionX != settings.positionX
            || oldValue.positionY != settings.positionY
        let behavior = oldValue.overlayEnabled != settings.overlayEnabled
            || oldValue.clickThrough != settings.clickThrough
            || oldValue.hideWhenPaused != settings.hideWhenPaused
            || oldValue.hideWhenNoLyrics != settings.hideWhenNoLyrics

        if structural || frameAffecting || behavior {
            scheduleOverlayUpdate(structural: structural)
        }
        // Pure visual/style changes are picked up by SwiftUI bindings.
    }

    /// Coalesces window work and runs it after the current SwiftUI update.
    /// Mutating @Published state or creating NSHostingViews while SwiftUI is
    /// evaluating a body is what produced the old
    /// "Publishing changes from within view updates" spin.
    private func scheduleOverlayUpdate(structural: Bool) {
        pendingStructuralOverlayUpdate = pendingStructuralOverlayUpdate || structural
        guard !overlayUpdateScheduled else { return }
        overlayUpdateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.overlayUpdateScheduled = false
            let structural = self.pendingStructuralOverlayUpdate
            self.pendingStructuralOverlayUpdate = false
            if structural {
                self.overlayController.update()
            } else {
                self.overlayController.updateVisuals()
            }
        }
    }

    /// Persisting on every drag event is wasteful; debounce briefly.
    private func scheduleSettingsSave() {
        saveWorkItem?.cancel()
        let settings = self.settings
        let item = DispatchWorkItem { settings.save() }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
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
