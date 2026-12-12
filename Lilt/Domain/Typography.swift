import AppKit
import CoreText
import SwiftUI

struct FontOption: Identifiable, Hashable {
    let id: String
    let displayName: String
    let detail: String
    let isBuiltIn: Bool
}

enum Typography {
    static let serifFamilyKey = "serif"
    static let posterBlackName = "PlayfairDisplayItalic-Black"
    static let posterBoldName = "PlayfairDisplayItalic-Bold"
    private static var didRegisterFonts = false
    static let sansFamilyKey = "system"
    static let roundedFamilyKey = "rounded"
    static let monoFamilyKey = "mono"

    static let builtInFamilies: [FontOption] = [
        FontOption(id: sansFamilyKey, displayName: "SF Pro", detail: "Sans", isBuiltIn: true),
        FontOption(id: serifFamilyKey, displayName: "New York", detail: "Serif", isBuiltIn: true),
        FontOption(id: roundedFamilyKey, displayName: "SF Pro Rounded", detail: "Soft sans", isBuiltIn: true),
        FontOption(id: monoFamilyKey, displayName: "SF Mono", detail: "Monospaced", isBuiltIn: true)
    ]

    static var installedFamilies: [FontOption] {
        NSFontManager.shared.availableFontFamilies
            .filter { !$0.hasPrefix(".") && !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { FontOption(id: $0, displayName: $0, detail: "Installed", isBuiltIn: false) }
    }

    static var allFamilies: [FontOption] { builtInFamilies + installedFamilies }

    /// Playfair Display ships with Lilt and gives the Poster preset its fat
    /// editorial serif. Registering it at launch means no install is needed.
    static func registerBundledFonts() {
        guard !didRegisterFonts else { return }
        didRegisterFonts = true
        guard let url = Bundle.main.url(forResource: "PlayfairDisplay-Italic", withExtension: "ttf") else {
            return
        }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    /// Heavy display serif used by the Poster preset. Falls back to New York
    /// Black Italic if the bundled font could not be loaded.
    static func posterFont(size: CGFloat, bold: Bool = false) -> Font {
        let name = bold ? posterBoldName : posterBlackName
        if NSFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: bold ? .bold : .black, design: .serif).italic()
    }

    static func displayName(for family: String) -> String {
        allFamilies.first(where: { $0.id == family })?.displayName ?? family
    }

    static func resolvedWeight(_ weight: LyricWeight) -> Font.Weight {
        switch weight {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        }
    }

    static func lineFont(_ settings: AppSettings, style: PresetStyle, size: CGFloat, bold: Bool = false) -> Font {
        if style.stackedWords {
            return posterFont(size: size, bold: bold)
        }
        let weight = resolvedWeight(settings.fontWeight)
        let builtIn = builtInFamilies.contains(where: { $0.id == settings.fontFamily })
        let useMono = builtIn && style.prefersMonospaced && settings.fontFamily != monoFamilyKey

        var font: Font
        if useMono {
            font = .system(size: size, weight: weight, design: .monospaced)
        } else {
            switch settings.fontFamily {
            case sansFamilyKey:
                font = .system(size: size, weight: weight, design: .default)
            case serifFamilyKey:
                font = .system(size: size, weight: weight, design: .serif)
            case roundedFamilyKey:
                font = .system(size: size, weight: weight, design: .rounded)
            case monoFamilyKey:
                font = .system(size: size, weight: weight, design: .monospaced)
            default:
                font = .custom(settings.fontFamily, size: size).weight(weight)
            }
        }

        if style.italic { font = font.italic() }
        return font
    }

    /// The amount of extra tracking in points for the active lyric.
    static func tracking(_ settings: AppSettings, style: PresetStyle, size: CGFloat) -> CGFloat {
        if style.stackedWords {
            return size * -0.012 + CGFloat(settings.letterSpacing) * 0.4
        }
        return size * style.trackingEm + CGFloat(settings.letterSpacing)
    }

    static func lineHeightFactor(_ settings: AppSettings) -> CGFloat {
        1.24 + CGFloat(min(settings.letterSpacing, 6)) * 0.004
    }
}

extension String {
    /// True when the first strongly directional scalar belongs to an RTL script.
    var containsRTL: Bool {
        for scalar in unicodeScalars {
            let value = scalar.value
            if (0x0590...0x05FF).contains(value) ||
                (0x0600...0x06FF).contains(value) ||
                (0x0700...0x074F).contains(value) ||
                (0x0750...0x077F).contains(value) ||
                (0x08A0...0x08FF).contains(value) ||
                (0xFB1D...0xFDFF).contains(value) ||
                (0xFE70...0xFEFF).contains(value) {
                return true
            }
            if CharacterSet.letters.contains(scalar) { return false }
        }
        return false
    }
}
