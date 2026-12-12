import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selectedTab: SidebarTab = .preview
    @State private var showingCacheCleared = false

    enum SidebarTab: String, CaseIterable, Identifiable {
        case preview = "Preview"
        case overlay = "Desktop"
        case style = "Style"
        case lyrics = "Lyrics"

        var id: String { rawValue }
        var icon: String {
            switch self {
            case .preview: return "play.rectangle"
            case .overlay: return "macwindow.on.rectangle"
            case .style: return "paintpalette"
            case .lyrics: return "text.quote"
            }
        }
    }

    var body: some View {
        ZStack {
            background

            HStack(spacing: 0) {
                sidebar
                    .frame(width: 240)
                    .padding(.vertical, 18)
                    .padding(.leading, 18)
                    .padding(.trailing, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        nowPlayingCard
                        previewCard

                        switch selectedTab {
                        case .preview:
                            quickControls
                        case .overlay:
                            overlaySettings
                        case .style:
                            styleSettings
                        case .lyrics:
                            lyricsSettings
                        }
                    }
                    .padding(28)
                    .padding(.top, 10)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(WindowAccessor())
        .onAppear {
            Task { @MainActor in
                model.start()
            }
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color(hex: 0xF4EEE7),
                    Color(hex: 0xEFE6DB)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(colorScheme == .dark ? 0 : 1)

            LinearGradient(
                colors: [
                    Color(hex: 0x141210),
                    Color(hex: 0x1C1714),
                    Color(hex: 0x110F0D)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(colorScheme == .dark ? 1 : 0)

            Circle()
                .fill(model.settings.highlightColor.color.opacity(colorScheme == .dark ? 0.16 : 0.12))
                .frame(width: 420, height: 420)
                .blur(radius: 40)
                .offset(x: 320, y: -220)

            Circle()
                .fill(model.settings.glowColor.color.opacity(colorScheme == .dark ? 0.12 : 0.10))
                .frame(width: 340, height: 340)
                .blur(radius: 20)
                .offset(x: -280, y: 280)
        }
        .ignoresSafeArea()
    }

    @Environment(\.colorScheme) private var colorScheme

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(model.settings.highlightColor.color.opacity(0.18))
                        Image(systemName: "music.note.list")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(model.settings.highlightColor.color)
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lilt")
                            .font(.system(size: 22, weight: .semibold, design: .serif))
                        Text("Lyrics on your desktop")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 10)

            VStack(spacing: 4) {
                ForEach(SidebarTab.allCases) { tab in
                    sidebarButton(tab)
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: Binding(get: { model.settings.overlayEnabled }, set: { model.settings.overlayEnabled = $0 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Desktop lyrics")
                            .font(.system(size: 13, weight: .medium))
                        Text(model.settings.overlayEnabled ? "Visible on your desktop" : "Hidden")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                HStack(spacing: 8) {
                    Circle()
                        .fill(model.isPlaying ? Color.green : Color.secondary.opacity(0.35))
                        .frame(width: 7, height: 7)
                    Text(model.statusMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .padding(14)
            .background(cardBackground(cornerRadius: 18))
        }
    }

    private func sidebarButton(_ tab: SidebarTab) -> some View {
        Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 18)
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: .medium))
                Spacer()
            }
            .foregroundStyle(selectedTab == tab ? Color.primary : Color.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selectedTab == tab ? Color.primary.opacity(0.07) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Make the song visible.")
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                Text("Lilt listens to what’s playing on your Mac and paints the lyrics on your desktop — quietly, locally, and in time.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 620, alignment: .leading)
            }
            Spacer()
            HStack(spacing: 10) {
                Button {
                    model.refreshNowPlaying()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)

                Button {
                    model.toggleOverlay()
                } label: {
                    Label(model.settings.overlayEnabled ? "Hide Lyrics" : "Show Lyrics",
                          systemImage: model.settings.overlayEnabled ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderedProminent)
                .tint(model.settings.highlightColor.color)
            }
        }
    }

    private var nowPlayingCard: some View {
        HStack(spacing: 18) {
            artworkView
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 6) {
                Text(model.activeTrack?.displayTitle ?? "Nothing playing")
                    .font(.system(size: 24, weight: .semibold, design: .serif))
                    .lineLimit(1)

                Text(model.activeTrack.map { "\($0.displayArtist) · \($0.displayAlbum)" } ?? "Play music in Apple Music, Spotify, or any app that reports Now Playing.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 10) {
                    Label(model.activeSourceName, systemImage: "dot.radiowaves.left.and.right")
                    Label(model.isPlaying ? "Playing" : "Paused", systemImage: model.isPlaying ? "play.fill" : "pause.fill")
                    Label(model.activeLyricsState.label, systemImage: lyricsStatusIcon)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)

                ProgressView(value: model.progress)
                    .tint(model.settings.highlightColor.color)
                    .frame(maxWidth: 420)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 10) {
                Text(timeString(model.displayPosition))
                    .font(.system(size: 28, weight: .medium, design: .rounded).monospacedDigit())
                Text(model.displayDuration > 0 ? "of \(timeString(model.displayDuration))" : "live position")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    private var artworkView: some View {
        Group {
            if let image = model.activeArtwork {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [model.settings.highlightColor.color.opacity(0.45), Color.black.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.quarternote.3")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
    }

    private var lyricsStatusIcon: String {
        switch model.activeLyricsState {
        case .ready: return "checkmark.circle"
        case .loading: return "ellipsis.circle"
        case .instrumental: return "pianokeys"
        case .unavailable: return "questionmark.circle"
        case .failed: return "exclamationmark.triangle"
        case .idle: return "music.note"
        }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Live preview")
                        .font(.system(size: 14, weight: .semibold))
                    Text("This is the same renderer used on your desktop. Changes apply instantly.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Preview demo lyrics", isOn: Binding(get: { model.isPreviewingDemo }, set: { model.setDemoPreview($0) }))
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            ZStack {
                previewBackground
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                VStack {
                    Spacer()
                    LiveStageView(model: model)
                    Spacer()
                }
            }
            .frame(height: 330)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    @ViewBuilder
    private var previewBackground: some View {
        if let image = model.activeArtwork {
            ZStack {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 36)
                    .scaleEffect(1.2)
                    .overlay(Color.black.opacity(0.36))
                LinearGradient(colors: [Color.black.opacity(0.15), Color.black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            }
        } else {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: 0x201815),
                        Color(hex: 0x0D0C0B),
                        Color(hex: 0x151311)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(model.settings.highlightColor.color.opacity(0.24))
                    .frame(width: 260, height: 260)
                    .blur(radius: 20)
                    .offset(x: 180, y: -40)
                Circle()
                    .fill(model.settings.glowColor.color.opacity(0.18))
                    .frame(width: 240, height: 240)
                    .blur(radius: 18)
                    .offset(x: -220, y: 110)
            }
        }
    }

    // MARK: - Quick controls

    private var quickControls: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Animation", subtitle: "Pick a motion style. The overlay updates immediately.")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(AnimationPreset.allCases) { preset in
                        presetCard(preset)
                    }
                }
                .padding(.vertical, 4)
            }

            Divider().padding(.vertical, 4)

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 16) {
                    sliderRow(title: "Animation speed", value: Binding(get: { model.settings.animationSpeed }, set: { model.settings.animationSpeed = $0 }), range: 0.5...1.8, format: "%.2f×")
                    sliderRow(title: "Glow", value: Binding(get: { model.settings.glowIntensity }, set: { model.settings.glowIntensity = $0 }), range: 0...1.5, format: "%.2f")
                    sliderRow(title: "Motion", value: Binding(get: { model.settings.motionIntensity }, set: { model.settings.motionIntensity = $0 }), range: 0...1.6, format: "%.2f")
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 16) {
                    Toggle("Respect Reduce Motion", isOn: Binding(get: { model.settings.respectReduceMotion }, set: { model.settings.respectReduceMotion = $0 }))
                    Toggle("Show upcoming lines", isOn: Binding(get: { model.settings.showUpcomingLines }, set: { model.settings.showUpcomingLines = $0 }))
                    Toggle("Show progress bar", isOn: Binding(get: { model.settings.showProgressBar }, set: { model.settings.showProgressBar = $0 }))
                }
                .frame(maxWidth: 280, alignment: .leading)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    private func presetCard(_ preset: AnimationPreset) -> some View {
        let selected = model.settings.animationPreset == preset
        return Button {
            model.applyPreset(preset)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: preset.symbol)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(model.settings.highlightColor.color)
                    }
                }
                Text(preset.name)
                    .font(.system(size: 14, weight: .semibold))
                Text(preset.tagline)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(width: 168, height: 132, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? model.settings.highlightColor.color.opacity(0.12) : Color.primary.opacity(0.04))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? model.settings.highlightColor.color.opacity(0.45) : Color.primary.opacity(0.06), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Overlay settings

    private var overlaySettings: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Desktop", subtitle: "The lyrics live on your desktop, behind your windows and above the wallpaper.")

            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 16) {
                GridRow {
                    settingLabel("Display")
                    Picker("Display", selection: Binding(get: { model.settings.displaySelection }, set: { model.settings.displaySelection = $0 })) {
                        Text("Main display").tag(DisplayTarget.main.rawValue)
                        Text("Active display").tag(DisplayTarget.active.rawValue)
                        Text("All displays").tag(DisplayTarget.all.rawValue)
                        Divider()
                        ForEach(NSScreen.screens.indices, id: \.self) { index in
                            let screen = NSScreen.screens[index]
                            let name = screen.localizedName
                            let id = screen.displayID ?? UInt32(index)
                            Text(name).tag(DisplayTarget.screenValue(id))
                        }
                    }
                    .frame(maxWidth: 320)
                }

                GridRow {
                    settingLabel("Background")
                    Picker("Background", selection: Binding(get: { model.settings.backgroundStyle }, set: { model.settings.backgroundStyle = $0 })) {
                        ForEach(OverlayBackgroundStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 360)
                }
            }

            Divider()

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 16) {
                    sliderRow(title: "Overlay opacity", value: Binding(get: { model.settings.opacity }, set: { model.settings.opacity = $0 }), range: 0.2...1.0, format: "%.2f")
                    sliderRow(title: "Overlay width", value: Binding(get: { model.settings.overlayWidth }, set: { model.settings.overlayWidth = $0 }), range: 420...1400, format: "%.0f pt")
                    sliderRow(title: "Font size", value: Binding(get: { model.settings.fontSize }, set: { model.settings.fontSize = $0 }), range: 24...96, format: "%.0f pt")
                    sliderRow(title: "Background strength", value: Binding(get: { model.settings.backgroundOpacity }, set: { model.settings.backgroundOpacity = $0 }), range: 0...1.0, format: "%.2f")
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Click-through (mouse passes through)", isOn: Binding(get: { model.settings.clickThrough }, set: { model.settings.clickThrough = $0 }))
                    Toggle("Hide when music is paused", isOn: Binding(get: { model.settings.hideWhenPaused }, set: { model.settings.hideWhenPaused = $0 }))
                    Toggle("Hide when lyrics are unavailable", isOn: Binding(get: { model.settings.hideWhenNoLyrics }, set: { model.settings.hideWhenNoLyrics = $0 }))

                    HStack(spacing: 10) {
                        Button("Reset Position") { model.settings.resetPosition() }
                        Button("Nudge Up") { model.settings.positionY = min(0.92, model.settings.positionY + 0.03) }
                        Button("Nudge Down") { model.settings.positionY = max(0.08, model.settings.positionY - 0.03) }
                    }
                    .controlSize(.small)
                    .padding(.top, 6)

                    Text(model.settings.clickThrough
                         ? "Tip: turn click-through off to drag the lyrics directly. Turn it back on when you're happy with the position."
                         : "Drag the lyrics on your desktop to place them. Your position is saved automatically.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 320, alignment: .leading)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    // MARK: - Style settings

    private var styleSettings: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Style", subtitle: "Type, color, and atmosphere.")

            VStack(alignment: .leading, spacing: 10) {
                Text("Theme")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(LyricTheme.all) { theme in
                            themeSwatch(theme)
                        }
                    }
                }
            }

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 16) {
                GridRow {
                    settingLabel("Font")
                    Picker("Font", selection: Binding(get: { model.settings.fontFamily }, set: { model.settings.fontFamily = $0; model.useCustomTheme() })) {
                        ForEach(Typography.builtInFamilies) { option in
                            Text(option.displayName).tag(option.id)
                        }
                        Divider()
                        ForEach(Typography.installedFamilies) { option in
                            Text(option.displayName).tag(option.id)
                        }
                    }
                    .frame(maxWidth: 320)
                }

                GridRow {
                    settingLabel("Weight")
                    Picker("Weight", selection: Binding(get: { model.settings.fontWeight }, set: { model.settings.fontWeight = $0 })) {
                        ForEach(LyricWeight.allCases) { weight in
                            Text(weight.title).tag(weight)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 420)
                }

                GridRow {
                    settingLabel("Alignment")
                    Picker("Alignment", selection: Binding(get: { model.settings.alignment }, set: { model.settings.alignment = $0 })) {
                        ForEach(LyricAlignment.allCases) { alignment in
                            Text(alignment.title).tag(alignment)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 260)
                }
            }

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 16) {
                    sliderRow(title: "Letter spacing", value: Binding(get: { model.settings.letterSpacing }, set: { model.settings.letterSpacing = $0; model.useCustomTheme() }), range: -1.5...8, format: "%.2f pt")
                    Toggle("Uppercase lyrics", isOn: Binding(get: { model.settings.uppercaseLyrics }, set: { model.settings.uppercaseLyrics = $0; model.useCustomTheme() }))
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    colorRow("Lyric color", color: Binding(get: { model.settings.textColor.color }, set: { model.settings.textColor = $0.rgba; model.useCustomTheme() }))
                    colorRow("Highlight", color: Binding(get: { model.settings.highlightColor.color }, set: { model.settings.highlightColor = $0.rgba; model.useCustomTheme() }))
                    colorRow("Upcoming / secondary", color: Binding(get: { model.settings.secondaryColor.color }, set: { model.settings.secondaryColor = $0.rgba; model.useCustomTheme() }))
                    colorRow("Glow", color: Binding(get: { model.settings.glowColor.color }, set: { model.settings.glowColor = $0.rgba; model.useCustomTheme() }))
                }
                .frame(maxWidth: 320)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    private func themeSwatch(_ theme: LyricTheme) -> some View {
        let selected = model.settings.themeID == theme.id
        return Button {
            model.applyTheme(theme)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(theme.text.color).frame(width: 10, height: 10)
                    Circle().fill(theme.highlight.color).frame(width: 10, height: 10)
                    Circle().fill(theme.secondary.color).frame(width: 10, height: 10)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                Text(theme.name)
                    .font(.system(size: 12, weight: .semibold))
                Text(theme.tagline)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .padding(12)
            .frame(width: 150, height: 84, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.tint.color.opacity(colorScheme == .dark ? 0.55 : 0.18))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? model.settings.highlightColor.color.opacity(0.7) : Color.primary.opacity(0.08), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Lyrics settings

    private var lyricsSettings: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Lyrics & timing", subtitle: "Make the words land exactly where they should.")

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 16) {
                    sliderRow(title: "Timing offset", value: Binding(get: { model.settings.timingOffset }, set: { model.settings.timingOffset = $0 }), range: -5...5, format: "%+.1f s")
                    Stepper("Upcoming lines: \(model.settings.upcomingLineCount)", value: Binding(get: { model.settings.upcomingLineCount }, set: { model.settings.upcomingLineCount = $0 }), in: 0...3)

                    Picker("Track info on overlay", selection: Binding(get: { model.settings.showTrackInfo }, set: { model.settings.showTrackInfo = $0 })) {
                        ForEach(TrackInfoVisibility.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 320)

                    HStack(spacing: 10) {
                        Button("-0.5s") { model.nudgeTiming(by: -0.5) }
                        Button("+0.5s") { model.nudgeTiming(by: 0.5) }
                        Button("Reset timing") { model.settings.timingOffset = 0 }
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    infoBlock(title: "Source", body: "Lyrics are fetched from LRCLIB, a free open lyrics database. Synced LRC is preferred; plain lyrics are used as a fallback.")
                    infoBlock(title: "Cache", body: "Downloaded lyrics are saved locally in Application Support so they appear instantly next time.")
                    infoBlock(title: "Privacy", body: "Lilt only sends the track title, artist, album, and duration needed to look up lyrics. No accounts, no telemetry, no listening history.")

                    HStack {
                        Button("Clear Lyrics Cache") {
                            model.clearLyricsCache()
                            showingCacheCleared = true
                        }
                        if showingCacheCleared {
                            Text("Cleared")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: 340, alignment: .leading)
            }
        }
        .padding(20)
        .background(cardBackground())
    }

    // MARK: - Helpers

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private func settingLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 110, alignment: .leading)
    }

    private func cardBackground(cornerRadius: CGFloat = 24) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.background.opacity(colorScheme == .dark ? 0.42 : 0.72))
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.thinMaterial)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .tint(model.settings.highlightColor.color)
        }
    }

    private func colorRow(_ title: String, color: Binding<Color>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
            Spacer()
            ColorPicker("", selection: color, supportsOpacity: false)
                .labelsHidden()
        }
    }

    private func infoBlock(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
            Text(body)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func timeString(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}

/// Scopes the 15 fps lyric clock to the stage itself so the surrounding
/// settings window does not re-evaluate its whole body on every tick.
private struct LiveStageView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let _ = model.settings.resolvedPreset.style.stackedWords ? model.posterTick : model.displayTick
        LyricsStageView(
            track: model.activeTrack ?? (model.isPreviewingDemo ? DemoContent.track : nil),
            timeline: model.activeTimeline.isEmpty && model.isPreviewingDemo ? DemoContent.timeline : model.activeTimeline,
            lyricsState: model.activeLyricsState,
            position: model.displayPosition,
            isPlaying: model.isPlaying,
            settings: model.settings,
            artworkPalette: model.artworkPalette,
            showsTrackInfo: true,
            compact: false
        )
        .padding(.horizontal, 30)
        .padding(.vertical, 28)
    }
}


/// Hands SwiftUI's settings window to the close guard so closing it hides the
/// window instead of ending the desktop lyrics session.
private struct WindowAccessor: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            install()
        }

        func install() {
            guard let window else { return }
            DispatchQueue.main.async {
                SettingsWindowGuard.shared.install(on: window)
            }
        }
    }

    func makeNSView(context: Context) -> NSView {
        Probe()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? Probe)?.install()
    }
}
