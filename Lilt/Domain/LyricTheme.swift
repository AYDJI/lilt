import SwiftUI

/// A coordinated lyric palette. Custom colors are stored separately in
/// `AppSettings`, so editing any color moves the theme to "Custom" without
/// destroying the rest of the palette.
struct LyricTheme: Identifiable, Equatable {
    let id: String
    let name: String
    let tagline: String
    let appearance: AppearanceMode
    let text: RGBA
    let highlight: RGBA
    let secondary: RGBA
    let glow: RGBA
    let tint: RGBA

    var isLight: Bool { appearance == .light }

    static let ember = LyricTheme(
        id: "ember",
        name: "Ember",
        tagline: "Ink, cream, and a live coal.",
        appearance: .dark,
        text: RGBA(hex: 0xF5E8D3),
        highlight: RGBA(hex: 0xFF6B45),
        secondary: RGBA(hex: 0xB7A590),
        glow: RGBA(hex: 0xFF9A5C),
        tint: RGBA(hex: 0x17100B)
    )

    static let lilac = LyricTheme(
        id: "lilac",
        name: "Lilac",
        tagline: "Lavender ink in low light.",
        appearance: .dark,
        text: RGBA(hex: 0xF1EAFB),
        highlight: RGBA(hex: 0xB79CEC),
        secondary: RGBA(hex: 0xB7ACCA),
        glow: RGBA(hex: 0x9B7BE0),
        tint: RGBA(hex: 0x120E18)
    )

    static let porcelain = LyricTheme(
        id: "porcelain",
        name: "Porcelain",
        tagline: "Morning light on printed paper.",
        appearance: .light,
        text: RGBA(hex: 0x211B16),
        highlight: RGBA(hex: 0xC13F2C),
        secondary: RGBA(hex: 0x7D7063),
        glow: RGBA(hex: 0xE3836B),
        tint: RGBA(hex: 0xF3EBDD)
    )

    static let tide = LyricTheme(
        id: "tide",
        name: "Tide",
        tagline: "Glass water, cold light.",
        appearance: .dark,
        text: RGBA(hex: 0xE9F2F1),
        highlight: RGBA(hex: 0x68DFC9),
        secondary: RGBA(hex: 0x91AEB0),
        glow: RGBA(hex: 0x4ACABB),
        tint: RGBA(hex: 0x071416)
    )

    static let moss = LyricTheme(
        id: "moss",
        name: "Moss",
        tagline: "Forest shade and new growth.",
        appearance: .dark,
        text: RGBA(hex: 0xEEF0DA),
        highlight: RGBA(hex: 0xD6E777),
        secondary: RGBA(hex: 0xA8AE8D),
        glow: RGBA(hex: 0xC7DB6F),
        tint: RGBA(hex: 0x0C130B)
    )

    static let rosewood = LyricTheme(
        id: "rosewood",
        name: "Rosewood",
        tagline: "Velvet, smoke, and a soft refrain.",
        appearance: .dark,
        text: RGBA(hex: 0xF4E2DC),
        highlight: RGBA(hex: 0xF07E95),
        secondary: RGBA(hex: 0xBE9B98),
        glow: RGBA(hex: 0xEE7C93),
        tint: RGBA(hex: 0x150B0C)
    )

    static let noir = LyricTheme(
        id: "noir",
        name: "Noir",
        tagline: "Nothing but the words.",
        appearance: .dark,
        text: RGBA(hex: 0xF6F4ED),
        highlight: RGBA(hex: 0xF6F4ED),
        secondary: RGBA(hex: 0x97948C),
        glow: RGBA(hex: 0xD8D4C8),
        tint: RGBA(hex: 0x080807)
    )

    static let all: [LyricTheme] = [.ember, .lilac, .porcelain, .tide, .moss, .rosewood, .noir]

    static func named(_ id: String) -> LyricTheme {
        all.first(where: { $0.id == id }) ?? .ember
    }

    func apply(to settings: inout AppSettings) {
        settings.themeID = id
        settings.textColor = text
        settings.highlightColor = highlight
        settings.secondaryColor = secondary
        settings.glowColor = glow
        settings.appearance = appearance
    }
}
