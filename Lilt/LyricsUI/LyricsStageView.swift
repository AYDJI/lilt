import AppKit
import SwiftUI

struct LyricsStageView: View {
    let track: Track?
    let timeline: LyricsTimeline
    let lyricsState: LyricsLoadState
    let position: TimeInterval
    let isPlaying: Bool
    let settings: AppSettings
    let artworkPalette: ArtworkPalette
    let showsTrackInfo: Bool
    let compact: Bool

    private var style: PresetStyle { settings.resolvedPreset.style }
    private var theme: ThemeColors { ThemeColors(settings: settings, palette: artworkPalette) }

    var body: some View {
        let activeIndex = timeline.activeIndex(at: position)
        let activeLine = activeIndex.flatMap { timeline.line(at: $0) }
        let upcoming = activeIndex.map { timeline.upcomingLines(after: $0, count: settings.clampedLineCount) } ?? []

        VStack(alignment: settings.alignment.swiftUIAlignment, spacing: compact ? 10 : 16) {
            if showsTrackInfo {
                trackHeader
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            ZStack {
                if style.stackedWords {
                    posterScrim
                } else {
                    stageBackground
                }

                VStack(alignment: settings.alignment.swiftUIAlignment, spacing: compact ? 14 : 20) {
                    if let track, track.hasUsableMetadata {
                        lyricBlock(activeIndex: activeIndex, activeLine: activeLine, upcoming: upcoming)
                    } else {
                        idleMessage(title: "Nothing playing", subtitle: "Start a song in Apple Music or Spotify.")
                    }
                }
                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
                .padding(.horizontal, compact ? 18 : 28)
                .padding(.vertical, compact ? 18 : 28)
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.easeInOut(duration: 0.35), value: track?.id)
        .animation(.easeInOut(duration: 0.25), value: settings.animationPreset)
        .animation(.easeInOut(duration: 0.25), value: settings.themeID)
    }

    // MARK: - Header

    private var trackHeader: some View {
        HStack(spacing: 10) {
            if settings.animationPreset == .pulse || settings.showProgressBar {
                miniIndicator
            }

            VStack(alignment: settings.alignment == .trailing ? .trailing : .leading, spacing: 2) {
                Text(track?.displayTitle ?? "Lilt")
                    .font(.system(size: compact ? 12 : 13, weight: .semibold, design: .default))
                    .foregroundStyle(theme.secondary.opacity(0.95))
                    .lineLimit(1)
                Text(track.map { "\($0.displayArtist)\($0.album.isEmpty ? "" : " · \($0.displayAlbum)")" } ?? "Desktop lyrics, locally.")
                    .font(.system(size: compact ? 10 : 11, weight: .medium, design: .default))
                    .foregroundStyle(theme.secondary.opacity(0.62))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if let source = lyricsStateLabel {
                Text(source)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.secondary.opacity(0.45))
                    .textCase(.uppercase)
                    .tracking(1.1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, compact ? 8 : 10)
    }

    private var miniIndicator: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<4, id: \.self) { index in
                Capsule()
                    .fill(theme.highlight.opacity(isPlaying ? 0.85 : 0.28))
                    .frame(width: 3, height: barHeight(index: index))
            }
        }
        .frame(width: 18, height: 16, alignment: .bottom)
        .accessibilityHidden(true)
    }

    /// Driven directly by song time instead of a repeatForever animation.
    /// Permanent animations on a view that is redrawn every tick were both
    /// expensive and prone to restarting mid-frame.
    private func barHeight(index: Int) -> CGFloat {
        guard isPlaying else { return 4 + CGFloat(index % 2) * 2 }
        let phase = position * 4.2 + Double(index) * 0.85
        return 5 + CGFloat((sin(phase) + 1) / 2) * 9
    }

    private var lyricsStateLabel: String? {
        switch lyricsState {
        case .loading: return "finding"
        case .instrumental: return "instrumental"
        case .unavailable: return "no lyrics"
        case .failed: return "offline"
        case .ready, .idle: return nil
        }
    }

    // MARK: - Stage

    /// A soft near-black pool under the Poster stack, so lavender type keeps
    /// the grainy, low-light look of the reference even over a bright desktop.
    @ViewBuilder
    private var posterScrim: some View {
        if settings.backgroundStyle == .none {
            Color.clear
        } else {
            // The dark pool is part of the Poster look, not a general backdrop,
            // so it keeps a floor even when the background slider is at zero.
            let strength = max(settings.backgroundOpacity, 0.85)
            RadialGradient(
                colors: [
                    Color(hex: 0x08060D).opacity(0.92 * strength),
                    Color(hex: 0x08060D).opacity(0.78 * strength),
                    Color(hex: 0x08060D).opacity(0.32 * strength),
                    .clear
                ],
                center: .center,
                startRadius: 40,
                endRadius: 640
            )
            .blur(radius: 14)
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var stageBackground: some View {
        switch settings.backgroundStyle {
        case .none:
            Color.clear
        case .halo:
            RoundedRectangle(cornerRadius: CGFloat(settings.cornerRadius), style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            theme.glow.opacity(0.18 * settings.backgroundOpacity * settings.glowIntensity),
                            theme.tint.opacity(0.08 * settings.backgroundOpacity),
                            .clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: compact ? 260 : 420
                    )
                )
                .blur(radius: 24)
                .allowsHitTesting(false)
        case .plate:
            RoundedRectangle(cornerRadius: CGFloat(settings.cornerRadius), style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.62 * settings.backgroundOpacity))
                .overlay {
                    RoundedRectangle(cornerRadius: CGFloat(settings.cornerRadius), style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    theme.tint.opacity(0.44 * settings.backgroundOpacity),
                                    theme.tint.opacity(0.18 * settings.backgroundOpacity)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: CGFloat(settings.cornerRadius), style: .continuous)
                        .strokeBorder(theme.text.opacity(0.08), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.14 * settings.backgroundOpacity), radius: 30, y: 16)
        }
    }

    @ViewBuilder
    private func lyricBlock(activeIndex: Int?, activeLine: LyricLine?, upcoming: [LyricLine]) -> some View {
        if timeline.isInstrumental {
            idleMessage(title: "Instrumental", subtitle: "No words on this one. Enjoy the sound.")
        } else if let activeLine {
            VStack(alignment: settings.alignment.swiftUIAlignment, spacing: compact ? 10 : 14) {
                activeLineView(line: activeLine)
                    .id("active-\(activeLine.id)-\(track?.id ?? "")")
                    .transition(lineTransition)
                    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))

                if settings.showUpcomingLines && !style.stackedWords && !upcoming.isEmpty {
                    VStack(alignment: settings.alignment.swiftUIAlignment, spacing: compact ? 6 : 8) {
                        ForEach(Array(upcoming.enumerated()), id: \.element.id) { item in
                            let line = item.element
                            let distance = item.offset
                            Text(displayText(line.text))
                                .font(Typography.lineFont(settings, style: style, size: upcomingFontSize(distance: distance)))
                                .tracking(Typography.tracking(settings, style: style, size: upcomingFontSize(distance: distance)))
                                .foregroundStyle(theme.secondary.opacity(upcomingOpacity(distance: distance)))
                                .blur(radius: upcomingBlur(distance: distance))
                                .multilineTextAlignment(textAlignment)
                                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
                                .lineLimit(2)
                        }
                    }
                    .padding(.top, compact ? 2 : 6)
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if timeline.isEmpty {
            switch lyricsState {
            case .loading:
                idleMessage(title: "Finding the words…", subtitle: "Checking LRCLIB for synced lyrics.")
            case .unavailable(let message):
                idleMessage(title: "No lyrics for this one", subtitle: message)
            case .failed(let message):
                idleMessage(title: "Couldn't reach lyrics", subtitle: message)
            case .instrumental:
                idleMessage(title: "Instrumental", subtitle: "No words on this one.")
            default:
                idleMessage(title: "Ready when the music is", subtitle: "Lyrics will appear here as soon as a song is playing.")
            }
        } else if let first = timeline.lines.first, position < first.start {
            VStack(alignment: settings.alignment.swiftUIAlignment, spacing: 10) {
                Text(displayText(first.text))
                    .font(Typography.lineFont(settings, style: style, size: settings.clampedFontSize * 0.72))
                    .foregroundStyle(theme.secondary.opacity(0.26))
                    .multilineTextAlignment(textAlignment)
                    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
                Text("Starting soon")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.secondary.opacity(0.45))
                    .textCase(.uppercase)
                    .tracking(1.6)
            }
        }
    }

    private var lineTransition: AnyTransition {
        let distance = CGFloat(style.entranceDistance) * CGFloat(settings.motionIntensity)
        switch style.lineEntrance {
        case .rise:
            return .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            )
        case .fade:
            return .opacity
        case .blur:
            return .modifier(
                active: BlurOpacityModifier(blur: 10, opacity: 0, y: distance * 0.35),
                identity: BlurOpacityModifier(blur: 0, opacity: 1, y: 0)
            )
        case .cut:
            return .opacity
        case .drop:
            return .modifier(
                active: BlurOpacityModifier(blur: 0, opacity: 0, y: -distance),
                identity: BlurOpacityModifier(blur: 0, opacity: 1, y: 0)
            )
        }
    }

    // MARK: - Active line

    @ViewBuilder
    private func activeLineView(line: LyricLine) -> some View {
        let words = line.words.isEmpty ? fallbackWords(for: line) : line.words
        let lineAge = max(0, position - line.start)
        let lineReveal = line.appearanceProgress(at: position, lineTransitionDuration: style.lineTransitionDuration)

        Group {
            if style.stackedWords {
                posterLine(words: words, lineID: line.id)
            } else if style.highlighter {
                highlightedLine(words: words, line: line)
            } else if style.underlineProgress {
                karaokeLine(words: words, line: line)
            } else {
                flowingWords(words: words, line: line, lineAge: lineAge, lineReveal: lineReveal)
            }
        }
    }

    private func flowingWords(words: [LyricWord], line: LyricLine, lineAge: Double, lineReveal: Double) -> some View {
        let baseSize = settings.clampedFontSize
        let leadingInset = settings.alignment == .leading ? CGFloat(0) : 0

        return FlowLayout(
            alignment: settings.alignment.swiftUIAlignment,
            horizontalSpacing: baseSize * 0.28,
            verticalSpacing: baseSize * 0.18
        ) {
            ForEach(Array(words.enumerated()), id: \.element.id) { pair in
                let index = pair.offset
                let word = pair.element
                wordView(word: word, index: index, line: line, lineAge: lineAge, lineReveal: lineReveal)
            }

            if style.caret && isPlaying {
                Rectangle()
                    .fill(theme.highlight.opacity(0.85))
                    .frame(width: max(2, baseSize * 0.06), height: baseSize * 0.95)
                    .opacity(caretOpacity)
                    .padding(.leading, leadingInset)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
    }

    private func wordView(word: LyricWord, index: Int, line: LyricLine, lineAge: Double, lineReveal: Double) -> some View {
        let progress = wordProgress(word: word, line: line)
        let isActive = progress > 0.001 && progress < 0.999
        let isSung = progress >= 0.999
        let baseSize = settings.clampedFontSize
        let rise = CGFloat(style.wordRise) * CGFloat(settings.motionIntensity)
        let stagger = min(0.28, Double(index) * 0.018)
        let localReveal = ((lineAge - stagger) / max(0.12, style.lineTransitionDuration * 0.65)).clamped(to: 0...1)
        let appear = style.lineEntrance == .cut ? 1 : localReveal
        let color = wordColor(progress: progress, isSung: isSung)
        let blur = unsungBlur(progress: progress) * (1 - max(progress, appear * 0.45))
        let yOffset = (1 - appear) * rise + (1 - progress) * (rise * 0.22)
        let scale = 1 + activeWordScale(progress: progress)
        let glow = activeGlow(progress: progress)
        let renderedText = displayText(word.text, progress: progress, isSung: isSung, isActive: isActive)
        let textOpacity = style.baseOpacity + (1 - style.baseOpacity) * max(appear * 0.7, progress)
        let rotation = Angle.degrees(style.wordRotation * (1 - progress) * Double(index % 2 == 0 ? -1 : 1))
        let shadowRadius1 = baseSize * 0.28 * CGFloat(settings.glowIntensity)
        let shadowRadius2 = baseSize * 0.62 * CGFloat(settings.glowIntensity)
        let font = Typography.lineFont(settings, style: style, size: baseSize)
        let tracking = Typography.tracking(settings, style: style, size: baseSize)

        return Text(renderedText)
            .font(font)
            .tracking(tracking)
            .foregroundStyle(color)
            .opacity(textOpacity)
            .blur(radius: blur)
            .scaleEffect(scale, anchor: .bottomLeading)
            .rotationEffect(rotation)
            .offset(y: yOffset)
            .shadow(color: theme.glow.opacity(glow), radius: shadowRadius1, x: 0, y: 0)
            .shadow(color: theme.glow.opacity(glow * 0.55), radius: shadowRadius2, x: 0, y: 0)
            .overlay(alignment: .leading) {
                capsuleOverlay(isActive: isActive, isSung: isSung, baseSize: baseSize)
            }
            .overlay(alignment: .bottomLeading) {
                echoOverlay(text: word.text, progress: progress, isActive: isActive, baseSize: baseSize, font: font, tracking: tracking)
            }
            .animation(.easeOut(duration: 0.16), value: isSung)
    }

    @ViewBuilder
    private func capsuleOverlay(isActive: Bool, isSung: Bool, baseSize: CGFloat) -> some View {
        if style.capsuleHighlight && (isActive || isSung) {
            RoundedRectangle(cornerRadius: baseSize * 0.35, style: .continuous)
                .fill(theme.highlight.opacity(isActive ? 0.18 : 0.10))
                .padding(.horizontal, -baseSize * 0.18)
                .padding(.vertical, -baseSize * 0.10)
                .blur(radius: 0.5)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func echoOverlay(text: String, progress: Double, isActive: Bool, baseSize: CGFloat, font: Font, tracking: CGFloat) -> some View {
        if style.echo && (isActive || progress > 0.2) {
            Text(displayText(text))
                .font(font)
                .tracking(tracking)
                .foregroundStyle(theme.highlight.opacity(0.14 * progress))
                .offset(x: 3, y: 4)
                .blur(radius: 1.2)
                .allowsHitTesting(false)
        }
    }

    private func karaokeLine(words: [LyricWord], line: LyricLine) -> some View {
        let baseSize = settings.clampedFontSize
        return VStack(alignment: settings.alignment.swiftUIAlignment, spacing: 10) {
            FlowLayout(
                alignment: settings.alignment.swiftUIAlignment,
                horizontalSpacing: baseSize * 0.28,
                verticalSpacing: baseSize * 0.18
            ) {
                ForEach(words) { word in
                    let progress = wordProgress(word: word, line: line)
                    Text(displayText(word.text))
                        .font(Typography.lineFont(settings, style: style, size: baseSize))
                        .tracking(Typography.tracking(settings, style: style, size: baseSize))
                        .foregroundStyle(theme.text.opacity(0.34))
                        .overlay(alignment: .leading) {
                            Text(displayText(word.text))
                                .font(Typography.lineFont(settings, style: style, size: baseSize))
                                .tracking(Typography.tracking(settings, style: style, size: baseSize))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [theme.highlight, theme.text.opacity(0.95)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .mask(alignment: .leading) {
                                    GeometryReader { proxy in
                                        Rectangle()
                                            .frame(width: proxy.size.width * progress)
                                    }
                                }
                                .shadow(color: theme.glow.opacity(0.35 * settings.glowIntensity * progress),
                                        radius: 10, x: 0, y: 0)
                        }
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.secondary.opacity(0.16))
                    Capsule()
                        .fill(
                            LinearGradient(colors: [theme.highlight.opacity(0.9), theme.glow.opacity(0.7)],
                                           startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: proxy.size.width * lineProgress(line))
                        .shadow(color: theme.glow.opacity(0.4 * settings.glowIntensity), radius: 8)
                }
            }
            .frame(height: 3)
            .opacity(settings.showProgressBar ? 0.9 : 0.0)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
    }

    private func highlightedLine(words: [LyricWord], line: LyricLine) -> some View {
        let baseSize = settings.clampedFontSize
        let lineProg = lineProgress(line)
        return FlowLayout(
            alignment: settings.alignment.swiftUIAlignment,
            horizontalSpacing: baseSize * 0.28,
            verticalSpacing: baseSize * 0.20
        ) {
            ForEach(words) { word in
                let progress = wordProgress(word: word, line: line)
                Text(displayText(word.text))
                    .font(Typography.lineFont(settings, style: style, size: baseSize))
                    .tracking(Typography.tracking(settings, style: style, size: baseSize))
                    .foregroundStyle(theme.text.opacity(0.28 + 0.72 * progress))
                    .padding(.horizontal, 2)
                    .padding(.vertical, 2)
                    .background(alignment: .leading) {
                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(theme.highlight.opacity(0.28 + 0.10 * lineProg))
                                .frame(width: proxy.size.width * progress)
                                .offset(y: proxy.size.height * 0.18)
                                .blur(radius: 0.4)
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
    }

    // MARK: - Poster

    private struct PosterWord: Identifiable {
        let word: LyricWord
        let index: Int
        let distance: Int

        var id: Int { word.id }
    }

    /// The Poster preset keeps the last few words of the line on screen as a
    /// descending stack. The current word is huge, the next one waits beneath
    /// it as a soft ghost, and old words shrink upward as the line moves on.
    ///
    /// This style only updates when the active word changes. Each word's
    /// entrance is a one-shot SwiftUI animation, so between words the overlay
    /// is completely static and costs nothing to display.
    private func posterLine(words: [LyricWord], lineID: Int) -> some View {
        let active = posterActiveIndex(words: words)
        let items = posterVisibleWords(words: words, active: active)
        let activeSize = min(max(84, settings.clampedFontSize * 2.9), 220)

        return ZStack {
            posterAtmosphere(activeSize: activeSize)
            posterDoodles(active: active, activeSize: activeSize, lineID: lineID)

            VStack(spacing: activeSize * -0.052) {
                ForEach(items) { item in
                    PosterWordView(
                        text: displayText(item.word.text),
                        index: item.index,
                        distance: item.distance,
                        activeSize: activeSize,
                        maxWidth: settings.clampedOverlayWidth - 72,
                        settings: settings,
                        style: style,
                        theme: theme
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, activeSize * 0.08)
    }

    private func posterActiveIndex(words: [LyricWord]) -> Int {
        guard !words.isEmpty else { return 0 }
        var active = 0
        for (index, word) in words.enumerated() {
            if position + 0.001 >= word.start {
                active = index
            }
        }
        return active
    }

    private func posterVisibleWords(words: [LyricWord], active: Int) -> [PosterWord] {
        guard !words.isEmpty, words.indices.contains(active) else { return [] }
        let maxPrevious = min(2, active)
        let first = max(0, active - maxPrevious)
        let last = min(words.count - 1, active + 1)
        guard first <= last else { return [] }
        return (first...last).map { index in
            PosterWord(word: words[index], index: index, distance: active - index)
        }
    }

    /// Sparse, hand-drawn marks around the stack. They change with the line
    /// and word so they feel sketched on rather than tiled wallpaper.
    @ViewBuilder
    private func posterDoodles(active: Int, activeSize: CGFloat, lineID: Int) -> some View {
        let variant = abs(lineID &* 7 &+ active &* 5) % 13
        let stroke = theme.highlight.opacity(0.55)
        let width = max(1.4, activeSize * 0.014)

        ZStack {
            if variant == 3 {
                PosterSparkle()
                    .stroke(stroke, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                    .frame(width: activeSize * 0.18, height: activeSize * 0.18)
                    .rotationEffect(.degrees(-9))
                    .offset(x: min(activeSize * 1.7, settings.clampedOverlayWidth * 0.36), y: -activeSize * 0.46)
            } else if variant == 7 {
                PosterScribble()
                    .stroke(stroke, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                    .frame(width: activeSize * 0.52, height: activeSize * 0.15)
                    .rotationEffect(.degrees(-4))
                    .offset(x: min(activeSize * 1.45, settings.clampedOverlayWidth * 0.31), y: activeSize * 0.58)
            } else if variant == 10 {
                PosterOrbit()
                    .stroke(stroke, style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .frame(width: activeSize * 0.30, height: activeSize * 0.23)
                    .rotationEffect(.degrees(14))
                    .offset(x: -activeSize * 1.5, y: -activeSize * 0.10)
            }
        }
        .transition(.scale(scale: 0.72).combined(with: .opacity))
        .animation(.easeOut(duration: 0.3), value: active)
        .allowsHitTesting(false)
    }

    private func posterAtmosphere(activeSize: CGFloat) -> some View {
        ZStack {
            RadialGradient(
                colors: [
                    Color.black.opacity(0.58),
                    Color.black.opacity(0.30),
                    .clear
                ],
                center: .center,
                startRadius: activeSize * 0.2,
                endRadius: activeSize * 2.4
            )

            RadialGradient(
                colors: [
                    theme.glow.opacity(0.30 * settings.glowIntensity * settings.backgroundOpacity),
                    theme.highlight.opacity(0.10 * settings.backgroundOpacity),
                    .clear
                ],
                center: .center,
                startRadius: activeSize * 0.1,
                endRadius: activeSize * 3.1
            )

            PosterGrain(opacity: 0.18)
                .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
                .padding(-activeSize * 0.5)
        }
        .frame(width: activeSize * 6, height: activeSize * 2.9)
        .allowsHitTesting(false)
    }

    // MARK: - Helpers

    private func wordProgress(word: LyricWord, line: LyricLine) -> Double {
        if position >= word.end { return 1 }
        if position <= word.start { return 0 }
        let raw = (position - word.start) / max(0.06, word.end - word.start)
        // Smooth the edges so the reveal doesn't chatter.
        return smoothstep(raw.clamped(to: 0...1))
    }

    private func lineProgress(_ line: LyricLine) -> Double {
        guard line.singEnd > line.start else { return position >= line.start ? 1 : 0 }
        return ((position - line.start) / (line.singEnd - line.start)).clamped(to: 0...1)
    }

    private func smoothstep(_ x: Double) -> Double {
        x * x * (3 - 2 * x)
    }

    private func wordColor(progress: Double, isSung: Bool) -> Color {
        if isSung {
            return theme.text
        }
        if progress <= 0.001 {
            return theme.secondary
        }
        // Blend from secondary to highlight/text as it sings.
        let mixed = theme.secondaryRGBA.mixed(with: theme.highlightRGBA, amount: progress * 0.85)
            .mixed(with: theme.textRGBA, amount: progress * 0.45)
        return Color(nsColor: mixed.nsColor)
    }

    private func activeWordScale(progress: Double) -> CGFloat {
        guard progress > 0, progress < 1 else { return 0 }
        let pulse = sin(progress * .pi)
        return CGFloat((style.activeScale - 1.0) * pulse * settings.motionIntensity)
    }

    private func activeGlow(progress: Double) -> Double {
        guard progress > 0 else { return 0 }
        let pulse = progress < 1 ? sin(progress * .pi) : 0.15
        return pulse * 0.55 * settings.glowIntensity * style.glowScale
    }

    private func unsungBlur(progress: Double) -> CGFloat {
        guard style.unsungBlur > 0 else { return 0 }
        let amount = (1 - progress) * style.unsungBlur
        return CGFloat(amount)
    }

    private func displayText(_ text: String, progress: Double = 1, isSung: Bool = true, isActive: Bool = false) -> String {
        var output = text
        if settings.uppercaseLyrics || style.uppercase {
            // Preserve natural case for scripts that don't benefit from shouting.
            if !text.containsRTL {
                output = output.uppercased()
            }
        }

        guard style.decode, !isSung else { return output }
        if progress >= 0.999 { return output }
        if progress <= 0.001 {
            return String(output.map { char in
                if char.isWhitespace { return char }
                let glyph = Self.glyphs.randomElement() ?? "░"
                return glyph
            })
        }

        let chars = Array(output)
        let revealCount = Int((Double(chars.count) * progress).rounded(.down))
        var result = ""
        result.reserveCapacity(chars.count)
        for (index, char) in chars.enumerated() {
            if char.isWhitespace || index < revealCount {
                result.append(char)
            } else if index == revealCount && isActive {
                // A "live" glyph at the reveal edge.
                let glyph = Self.glyphs[abs((Int(position * 18) + index)) % Self.glyphs.count]
                result.append(glyph)
            } else {
                // Stable-ish noise per frame bucket so it feels like a decode.
                let bucket = Int(position * 12)
                let seed = abs(bucket &* 31 &+ index &* 17 &+ char.unicodeScalars.first.map { Int($0.value) }! % 29)
                result.append(Self.glyphs[seed % Self.glyphs.count])
            }
        }
        return result
    }

    private static let glyphs: [Character] = Array("█▓▒░#*+<>/\\=~01ΔΛЖΨΩ")

    private var caretOpacity: Double {
        let phase = position.truncatingRemainder(dividingBy: 0.9)
        return phase < 0.45 ? 0.95 : 0.15
    }

    private var textAlignment: TextAlignment {
        switch settings.alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func upcomingFontSize(distance: Int) -> CGFloat {
        let base = settings.clampedFontSize * 0.46
        return max(16, base - CGFloat(distance) * 3)
    }

    private func upcomingOpacity(distance: Int) -> Double {
        let base = 0.42 - Double(distance) * 0.09
        return max(0.16, base)
    }

    private func upcomingBlur(distance: Int) -> CGFloat {
        distance == 0 ? 0 : 0.2
    }

    private func fallbackWords(for line: LyricLine) -> [LyricWord] {
        LyricsTimelineBuilder.standardWords(text: line.text, lineStart: line.start, singEnd: line.singEnd)
    }

    private func idleMessage(title: String, subtitle: String) -> some View {
        VStack(alignment: settings.alignment.swiftUIAlignment, spacing: 8) {
            Text(title)
                .font(.system(size: compact ? 18 : 24, weight: .semibold, design: settings.fontFamily == Typography.serifFamilyKey ? .serif : .default))
                .foregroundStyle(theme.text.opacity(0.88))
                .multilineTextAlignment(textAlignment)
            Text(subtitle)
                .font(.system(size: compact ? 12 : 14, weight: .medium, design: .default))
                .foregroundStyle(theme.secondary.opacity(0.62))
                .multilineTextAlignment(textAlignment)
                .frame(maxWidth: compact ? 340 : 560)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: settings.alignment.swiftUIAlignment, vertical: .center))
        .padding(.vertical, compact ? 18 : 28)
    }
}

private struct ThemeColors {
    let text: Color
    let highlight: Color
    let secondary: Color
    let glow: Color
    let tint: Color
    let textRGBA: RGBA
    let highlightRGBA: RGBA
    let secondaryRGBA: RGBA

    init(settings: AppSettings, palette: ArtworkPalette) {
        self.textRGBA = settings.textColor
        self.highlightRGBA = settings.highlightColor
        self.secondaryRGBA = settings.secondaryColor

        self.text = settings.textColor.color
        // A small touch of artwork influence keeps the overlay feeling alive
        // without overriding the user's chosen theme.
        let artMixed = settings.highlightColor.mixed(with: palette.primary, amount: 0.12)
        self.highlight = artMixed.color
        self.secondary = settings.secondaryColor.color
        self.glow = settings.glowColor.mixed(with: palette.primary, amount: 0.18).color
        self.tint = palette.background.mixed(with: settings.highlightColor, amount: 0.10).color
    }
}

private struct BlurOpacityModifier: ViewModifier {
    let blur: CGFloat
    let opacity: Double
    let y: CGFloat

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .opacity(opacity)
            .offset(y: y)
    }
}


private struct PosterSparkle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let inset = radius * 0.24
        path.move(to: CGPoint(x: c.x, y: c.y - radius))
        path.addLine(to: CGPoint(x: c.x + inset, y: c.y - inset))
        path.addLine(to: CGPoint(x: c.x + radius, y: c.y))
        path.addLine(to: CGPoint(x: c.x + inset, y: c.y + inset))
        path.addLine(to: CGPoint(x: c.x, y: c.y + radius))
        path.addLine(to: CGPoint(x: c.x - inset, y: c.y + inset))
        path.addLine(to: CGPoint(x: c.x - radius, y: c.y))
        path.addLine(to: CGPoint(x: c.x - inset, y: c.y - inset))
        path.closeSubpath()
        return path
    }
}

private struct PosterScribble: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let mid = rect.midY
        let h = rect.height * 0.5
        path.move(to: CGPoint(x: 0, y: mid))
        path.addCurve(
            to: CGPoint(x: w * 0.34, y: mid),
            control1: CGPoint(x: w * 0.10, y: mid - h),
            control2: CGPoint(x: w * 0.22, y: mid + h)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.68, y: mid),
            control1: CGPoint(x: w * 0.44, y: mid - h),
            control2: CGPoint(x: w * 0.56, y: mid + h)
        )
        path.addCurve(
            to: CGPoint(x: w, y: mid),
            control1: CGPoint(x: w * 0.78, y: mid - h),
            control2: CGPoint(x: w * 0.90, y: mid + h)
        )
        return path
    }
}

private struct PosterOrbit: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2
        let ry = rect.height / 2
        path.addArc(
            center: c,
            radius: min(rx, ry),
            startAngle: .degrees(-24),
            endAngle: .degrees(214),
            clockwise: false
        )
        return path
    }
}

/// One word in the Poster stack. Its entrance animation only runs when the
/// word becomes the active one; afterwards the word holds still.
private struct PosterWordView: View {
    let text: String
    let index: Int
    let distance: Int
    let activeSize: CGFloat
    let maxWidth: CGFloat
    let settings: AppSettings
    let style: PresetStyle
    let theme: ThemeColors

    @State private var reveal: CGFloat = 0

    private var isActive: Bool { distance == 0 }
    private var isNext: Bool { distance < 0 }

    private var scale: CGFloat {
        if distance == 0 { return 1 }
        if distance < 0 { return 0.34 }
        switch distance {
        case 1: return 0.66
        case 2: return 0.48
        default: return 0.34
        }
    }

    var body: some View {
        let size = activeSize * scale
        let tracking = Typography.tracking(settings, style: style, size: size)
        let font = Typography.posterFont(size: size, bold: !isActive)
        let shown = isActive ? reveal : 1
        let baseRotation: Double = index.isMultiple(of: 2) ? -3.1 : 1.9
        let kick: Double = index.isMultiple(of: 2) ? 3.4 : -3.0
        let rotation = baseRotation + (1 - shown) * kick
        // Blur is fixed per word: animating a text blur re-rasterizes glyphs
        // every frame. The trailing copies carry the motion instead.
        // Previous words stay crisp; only the waiting next word gets a ghost
        // blur. A fixed blur also avoids per-frame glyph re-rasterization.
        let blur: CGFloat = isNext ? 4.5 : 0
        let opacity: Double = isActive
            ? 0.08 + 0.92 * Double(shown)
            : (isNext ? 0.22 : max(0.5, 0.98 - Double(max(0, distance - 1)) * 0.16))
        let yOffset: CGFloat = isActive
            ? (1 - shown) * 26 - activeSize * 0.02
            : (isNext ? activeSize * 0.03 : 0)
        let wordScale = isActive ? 0.82 + 0.18 * shown : 1

        ZStack {
            if isActive {
                ForEach(0..<3, id: \.self) { trail in
                    Text(text)
                        .font(font)
                        .tracking(tracking)
                        .foregroundStyle(theme.highlight.opacity((1 - Double(shown)) * 0.14 * (1 - Double(trail) * 0.2)))
                        .blur(radius: CGFloat(trail + 1) * 2.4)
                        .offset(
                            x: CGFloat(trail.isMultiple(of: 2) ? 1 : -1),
                            y: CGFloat(trail + 1) * size * 0.07
                        )
                        .allowsHitTesting(false)
                }
            }

            Group {
                if isActive {
                    Text(text)
                        .foregroundStyle(activeGradient)
                } else if isNext {
                    Text(text)
                        .foregroundStyle(theme.highlight.opacity(0.22))
                } else {
                    Text(text)
                        .foregroundStyle(theme.text.opacity(opacity))
                }
            }
            .font(font)
            .tracking(tracking)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .opacity(opacity)
            .blur(radius: blur)
        }
        .scaleEffect(wordScale)
        .rotationEffect(.degrees(rotation))
        .offset(x: isActive ? 0 : (index.isMultiple(of: 2) ? -6 : 8), y: yOffset)
        .frame(maxWidth: maxWidth)
        .onAppear {
            if isActive {
                reveal = 0
                withAnimation(.easeOut(duration: 0.32)) { reveal = 1 }
            } else {
                reveal = 1
            }
        }
        .onChange(of: distance) { _, newValue in
            if newValue == 0 {
                reveal = 0
                withAnimation(.easeOut(duration: 0.32)) { reveal = 1 }
            } else {
                reveal = 1
            }
        }
    }

    private var activeGradient: LinearGradient {
        LinearGradient(
            colors: [
                theme.text,
                theme.text.opacity(0.96),
                theme.highlight
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// A cached, tiled paper-grain texture used by the Poster preset.
private struct PosterGrain: View {
    var opacity: Double

    var body: some View {
        Image(nsImage: Self.texture)
            .resizable(resizingMode: .tile)
            .opacity(opacity)
            .blendMode(.softLight)
            .allowsHitTesting(false)
    }

    private static let texture: NSImage = {
        let pointSize = CGSize(width: 160, height: 160)
        let image = NSImage(size: pointSize)
        image.lockFocus()
        defer { image.unlockFocus() }

        NSColor.clear.setFill()
        NSRect(origin: .zero, size: pointSize).fill()
        var generator = PosterNoise(seed: 0x51A7E)
        for _ in 0..<3_600 {
            let x = CGFloat(generator.nextUnit()) * pointSize.width
            let y = CGFloat(generator.nextUnit()) * pointSize.height
            let bright = generator.nextUnit() > 0.48
            let alpha = 0.05 + CGFloat(generator.nextUnit()) * 0.16
            NSColor(white: bright ? 1 : 0, alpha: alpha).setFill()
            NSRect(x: x, y: y, width: 1.2, height: 1.2).fill()
        }
        return image
    }()
}

private struct PosterNoise {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func nextUnit() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double((state >> 33) & 0xFFFF) / Double(0xFFFF)
    }
}
