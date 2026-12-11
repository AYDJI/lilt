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
                stageBackground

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
                    .animation(
                        isPlaying
                            ? .easeInOut(duration: 0.28).repeatForever(autoreverses: true).delay(Double(index) * 0.07)
                            : .easeOut(duration: 0.2),
                        value: isPlaying
                    )
            }
        }
        .frame(width: 18, height: 16, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int) -> CGFloat {
        guard isPlaying else { return 4 + CGFloat(index % 2) * 2 }
        let heights: [CGFloat] = [7, 14, 9, 16]
        return heights[index % heights.count]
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

                if settings.showUpcomingLines && !upcoming.isEmpty {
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
            if style.highlighter {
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
