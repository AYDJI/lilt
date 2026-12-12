import SwiftUI

enum LyricHighlightMode: String {
    case tint
    case wipe
    case highlighter
    case capsule
}

enum LineEntrance: String {
    case rise
    case fade
    case blur
    case cut
    case drop
}

enum StageTexture: String {
    case none
    case grain
    case scanlines
    case paper
}

struct PresetStyle {
    var highlightMode: LyricHighlightMode = .tint
    var revealUnit: RevealUnit = .word
    var baseOpacity: Double = 0.28
    var unsungBlur: Double = 0
    var wordRise: Double = 8
    var lineEntrance: LineEntrance = .rise
    var entranceDistance: Double = 18
    var activeScale: Double = 1.04
    var activeLift: Double = 0
    var glowScale: Double = 1
    var wordRotation: Double = 0
    var trackingEm: Double = 0
    var uppercase = false
    var prefersMonospaced = false
    var italic = false
    var decode = false
    var caret = false
    var echo = false
    var texture: StageTexture = .none
    var equalizer = false
    var underlineProgress = false
    var capsuleHighlight = false
    var highlighter = false
    var stackedWords = false
    var lineTransitionDuration: Double = 0.38

    enum RevealUnit: String { case word, character }
}

enum AnimationPreset: String, Codable, CaseIterable, Identifiable {
    case afterglow
    case lilt
    case karaoke
    case decode
    case typewriter
    case focus
    case echo
    case monolith
    case pulse
    case paper
    case poster

    var id: String { rawValue }

    var name: String {
        switch self {
        case .afterglow: return "Afterglow"
        case .lilt: return "Lilt"
        case .karaoke: return "Karaoke"
        case .decode: return "Decode"
        case .typewriter: return "Typewriter"
        case .focus: return "Follow Focus"
        case .echo: return "Echo"
        case .monolith: return "Monolith"
        case .pulse: return "Pulse"
        case .paper: return "Highlighter"
        case .poster: return "Poster"
        }
    }

    var tagline: String {
        switch self {
        case .afterglow: return "Words catch the light as they're sung."
        case .lilt: return "A soft, staggered float. Italic by nature."
        case .karaoke: return "A clean color wipe. Nothing in the way."
        case .decode: return "Glyphs resolve into the line, signal by signal."
        case .typewriter: return "The lyric types itself out, one letter at a time."
        case .focus: return "The sung word sharpens; the rest falls out of focus."
        case .echo: return "Quiet afterimages trail the active word."
        case .monolith: return "Huge type lands in blocks and owns the frame."
        case .pulse: return "Capsules and a tiny meter move with the line."
        case .paper: return "A moving marker over warm, printed type."
        case .poster: return "Words stack into a huge, living type poster."
        }
    }

    var category: String {
        switch self {
        case .afterglow, .pulse: return "Glow"
        case .lilt, .paper, .poster: return "Editorial"
        case .karaoke: return "Clean"
        case .decode, .typewriter: return "Machine"
        case .focus, .echo, .monolith: return "Cinematic"
        }
    }

    var symbol: String {
        switch self {
        case .afterglow: return "sun.max"
        case .lilt: return "wind"
        case .karaoke: return "music.note"
        case .decode: return "terminal"
        case .typewriter: return "keyboard"
        case .focus: return "camera.aperture"
        case .echo: return "square.on.square"
        case .monolith: return "rectangle.portrait"
        case .pulse: return "waveform"
        case .paper: return "doc.text"
        case .poster: return "textformat.size"
        }
    }

    var style: PresetStyle {
        switch self {
        case .afterglow:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.27,
                unsungBlur: 0,
                wordRise: 10,
                lineEntrance: .rise,
                entranceDistance: 18,
                activeScale: 1.045,
                activeLift: -1,
                glowScale: 1.15,
                trackingEm: 0.002,
                texture: .grain
            )
        case .lilt:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.23,
                wordRise: 18,
                lineEntrance: .blur,
                entranceDistance: 12,
                activeScale: 1.03,
                glowScale: 0.65,
                wordRotation: 0.65,
                trackingEm: 0.014,
                italic: true,
                texture: .grain,
                lineTransitionDuration: 0.5
            )
        case .karaoke:
            return PresetStyle(
                highlightMode: .wipe,
                baseOpacity: 0.3,
                wordRise: 0,
                lineEntrance: .fade,
                activeScale: 1.0,
                glowScale: 0.3,
                trackingEm: 0.002,
                underlineProgress: true
            )
        case .decode:
            return PresetStyle(
                highlightMode: .tint,
                revealUnit: .character,
                baseOpacity: 0.2,
                wordRise: 4,
                lineEntrance: .fade,
                activeScale: 1.015,
                glowScale: 1.0,
                trackingEm: 0.035,
                uppercase: true,
                prefersMonospaced: true,
                decode: true,
                texture: .scanlines
            )
        case .typewriter:
            return PresetStyle(
                highlightMode: .tint,
                revealUnit: .character,
                baseOpacity: 0.16,
                wordRise: 0,
                lineEntrance: .cut,
                activeScale: 1.0,
                glowScale: 0.35,
                caret: true,
                texture: .none
            )
        case .focus:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.14,
                unsungBlur: 9,
                wordRise: 0,
                lineEntrance: .blur,
                entranceDistance: 16,
                activeScale: 1.07,
                activeLift: -2,
                glowScale: 1.35,
                texture: .none,
                lineTransitionDuration: 0.6
            )
        case .echo:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.18,
                wordRise: 9,
                lineEntrance: .fade,
                activeScale: 1.04,
                glowScale: 0.85,
                echo: true,
                texture: .grain
            )
        case .monolith:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.13,
                wordRise: 26,
                lineEntrance: .drop,
                entranceDistance: 34,
                activeScale: 1.045,
                activeLift: -1,
                glowScale: 0.3,
                trackingEm: -0.02,
                uppercase: true,
                texture: .none,
                lineTransitionDuration: 0.42
            )
        case .pulse:
            return PresetStyle(
                highlightMode: .capsule,
                baseOpacity: 0.3,
                wordRise: 4,
                lineEntrance: .rise,
                entranceDistance: 10,
                activeScale: 1.035,
                glowScale: 0.45,
                equalizer: true,
                capsuleHighlight: true
            )
        case .paper:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.25,
                wordRise: 0,
                lineEntrance: .fade,
                activeScale: 1.02,
                glowScale: 0.2,
                trackingEm: 0.004,
                texture: .paper,
                highlighter: true
            )
        case .poster:
            return PresetStyle(
                highlightMode: .tint,
                baseOpacity: 0.16,
                wordRise: 24,
                lineEntrance: .blur,
                entranceDistance: 34,
                activeScale: 1.05,
                glowScale: 0.95,
                trackingEm: -0.012,
                italic: true,
                texture: .grain,
                stackedWords: true,
                lineTransitionDuration: 0.5
            )
        }
    }
}

extension AppSettings {
    var resolvedPreset: AnimationPreset { animationPreset }
    var effectiveTheme: LyricTheme { LyricTheme.named(themeID) }

    /// User font size, clamped to a safe range for the metrics engine.
    var clampedFontSize: CGFloat { CGFloat(fontSize.clamped(to: 22...120)) }
    var clampedOverlayWidth: CGFloat { CGFloat(overlayWidth.clamped(to: 380...1400)) }
    var clampedLineCount: Int { upcomingLineCount.clamped(to: 0...3) }
}
