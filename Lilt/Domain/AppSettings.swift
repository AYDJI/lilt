import Foundation
import SwiftUI

enum PresentationMode: String, Codable, CaseIterable, Identifiable {
    case floating
    case desktop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .floating: return "Always on top"
        case .desktop: return "Desktop level"
        }
    }

    var subtitle: String {
        switch self {
        case .floating: return "Lyrics float above every app and full-screen space."
        case .desktop: return "Lyrics sit above the wallpaper, behind your windows."
        }
    }
}

enum LyricAlignment: String, Codable, CaseIterable, Identifiable {
    case leading
    case center
    case trailing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leading: return "Left"
        case .center: return "Center"
        case .trailing: return "Right"
        }
    }

    var swiftUIAlignment: HorizontalAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

enum TrackInfoVisibility: String, Codable, CaseIterable, Identifiable {
    case auto
    case always
    case never

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto"
        case .always: return "Always"
        case .never: return "Never"
        }
    }
}

enum OverlayBackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case none
    case halo
    case plate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "None"
        case .halo: return "Halo"
        case .plate: return "Plate"
        }
    }

    var detail: String {
        switch self {
        case .none: return "Pure type over your desktop."
        case .halo: return "A soft, artwork-fed glow behind the words."
        case .plate: return "A tinted glass panel under the lyrics."
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

enum LyricWeight: String, Codable, CaseIterable, Identifiable {
    case light
    case regular
    case medium
    case semibold
    case bold

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light"
        case .regular: return "Regular"
        case .medium: return "Medium"
        case .semibold: return "Semibold"
        case .bold: return "Bold"
        }
    }
}

/// All user-facing preferences. The structure is versioned and decoded field by
/// field so adding features never wipes a person's setup.
struct AppSettings: Codable, Equatable {
    static let defaultsKey = "app.lilt.settings.v1"

    // Overlay
    var overlayEnabled = true
    var presentation: PresentationMode = .floating
    var displaySelection = DisplayTarget.main.rawValue
    var clickThrough = true
    var hideWhenPaused = false
    var hideWhenNoLyrics = false
    var opacity = 1.0
    var fontSize = 46.0
    var overlayWidth = 880.0
    var positionX = 0.5
    var positionY = 0.56
    var alignment: LyricAlignment = .center
    var showUpcomingLines = true
    var upcomingLineCount = 2
    var showTrackInfo: TrackInfoVisibility = .auto
    var showProgressBar = true
    var backgroundStyle: OverlayBackgroundStyle = .halo
    var backgroundOpacity = 0.48
    var cornerRadius = 30.0

    // Typography & motion
    var animationPreset: AnimationPreset = .afterglow
    var animationSpeed = 1.0
    var glowIntensity = 0.78
    var motionIntensity = 1.0
    var respectReduceMotion = true
    var fontFamily = "serif"
    var fontWeight: LyricWeight = .semibold
    var uppercaseLyrics = false
    var letterSpacing = 0.0
    var themeID = "ember"
    var textColor = RGBA(hex: 0xF5E8D3)
    var highlightColor = RGBA(hex: 0xFF6B45)
    var secondaryColor = RGBA(hex: 0xB7A590)
    var glowColor = RGBA(hex: 0xFF9A5C)
    var appearance: AppearanceMode = .dark

    // Behavior
    var appAppearance: AppearanceMode = .system
    var launchAtLogin = false
    var timingOffset = 0.0
    var showMenuBarIcon = true

    init() {}

    private enum CodingKeys: String, CodingKey {
        case overlayEnabled, presentation, displaySelection, clickThrough, hideWhenPaused,
             hideWhenNoLyrics, opacity, fontSize, overlayWidth, positionX, positionY, alignment,
             showUpcomingLines, upcomingLineCount, showTrackInfo, showProgressBar,
             backgroundStyle, backgroundOpacity, cornerRadius, animationPreset, animationSpeed,
             glowIntensity, motionIntensity, respectReduceMotion, fontFamily, fontWeight,
             uppercaseLyrics, letterSpacing, themeID, textColor, highlightColor, secondaryColor,
             glowColor, appearance, appAppearance, launchAtLogin, timingOffset, showMenuBarIcon
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = AppSettings()

        func value<T: Decodable>(_ key: CodingKeys, _ defaultValue: T) -> T {
            (try? container.decode(T.self, forKey: key)) ?? defaultValue
        }

        overlayEnabled = value(.overlayEnabled, fallback.overlayEnabled)
        presentation = value(.presentation, fallback.presentation)
        displaySelection = value(.displaySelection, fallback.displaySelection)
        clickThrough = value(.clickThrough, fallback.clickThrough)
        hideWhenPaused = value(.hideWhenPaused, fallback.hideWhenPaused)
        hideWhenNoLyrics = value(.hideWhenNoLyrics, fallback.hideWhenNoLyrics)
        opacity = value(.opacity, fallback.opacity)
        fontSize = value(.fontSize, fallback.fontSize)
        overlayWidth = value(.overlayWidth, fallback.overlayWidth)
        positionX = value(.positionX, fallback.positionX)
        positionY = value(.positionY, fallback.positionY)
        alignment = value(.alignment, fallback.alignment)
        showUpcomingLines = value(.showUpcomingLines, fallback.showUpcomingLines)
        upcomingLineCount = value(.upcomingLineCount, fallback.upcomingLineCount)
        showTrackInfo = value(.showTrackInfo, fallback.showTrackInfo)
        showProgressBar = value(.showProgressBar, fallback.showProgressBar)
        backgroundStyle = value(.backgroundStyle, fallback.backgroundStyle)
        backgroundOpacity = value(.backgroundOpacity, fallback.backgroundOpacity)
        cornerRadius = value(.cornerRadius, fallback.cornerRadius)
        animationPreset = value(.animationPreset, fallback.animationPreset)
        animationSpeed = value(.animationSpeed, fallback.animationSpeed)
        glowIntensity = value(.glowIntensity, fallback.glowIntensity)
        motionIntensity = value(.motionIntensity, fallback.motionIntensity)
        respectReduceMotion = value(.respectReduceMotion, fallback.respectReduceMotion)
        fontFamily = value(.fontFamily, fallback.fontFamily)
        fontWeight = value(.fontWeight, fallback.fontWeight)
        uppercaseLyrics = value(.uppercaseLyrics, fallback.uppercaseLyrics)
        letterSpacing = value(.letterSpacing, fallback.letterSpacing)
        themeID = value(.themeID, fallback.themeID)
        textColor = value(.textColor, fallback.textColor)
        highlightColor = value(.highlightColor, fallback.highlightColor)
        secondaryColor = value(.secondaryColor, fallback.secondaryColor)
        glowColor = value(.glowColor, fallback.glowColor)
        appearance = value(.appearance, fallback.appearance)
        appAppearance = value(.appAppearance, fallback.appAppearance)
        launchAtLogin = value(.launchAtLogin, fallback.launchAtLogin)
        timingOffset = value(.timingOffset, fallback.timingOffset)
        showMenuBarIcon = value(.showMenuBarIcon, fallback.showMenuBarIcon)
    }

    static func load(from defaults: UserDefaults = .standard) -> AppSettings {
        guard let data = defaults.data(forKey: defaultsKey) else { return AppSettings() }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            Log.settings.error("Could not decode settings: \(error.localizedDescription, privacy: .public)")
            return AppSettings()
        }
    }

    func save(to defaults: UserDefaults = .standard) {
        do {
            let data = try JSONEncoder().encode(self)
            defaults.set(data, forKey: Self.defaultsKey)
        } catch {
            Log.settings.error("Could not encode settings: \(error.localizedDescription, privacy: .public)")
        }
    }

    mutating func resetPosition() {
        positionX = 0.5
        positionY = 0.56
    }

    mutating func resetAppearance() {
        let defaults = AppSettings()
        fontSize = defaults.fontSize
        overlayWidth = defaults.overlayWidth
        alignment = defaults.alignment
        showUpcomingLines = defaults.showUpcomingLines
        upcomingLineCount = defaults.upcomingLineCount
        backgroundStyle = defaults.backgroundStyle
        backgroundOpacity = defaults.backgroundOpacity
        opacity = defaults.opacity
        fontFamily = defaults.fontFamily
        fontWeight = defaults.fontWeight
        uppercaseLyrics = defaults.uppercaseLyrics
        letterSpacing = defaults.letterSpacing
        themeID = defaults.themeID
        textColor = defaults.textColor
        highlightColor = defaults.highlightColor
        secondaryColor = defaults.secondaryColor
        glowColor = defaults.glowColor
        appearance = defaults.appearance
        animationPreset = defaults.animationPreset
        animationSpeed = defaults.animationSpeed
        glowIntensity = defaults.glowIntensity
        motionIntensity = defaults.motionIntensity
    }
}

enum DisplayTarget: String {
    case main
    case all
    case active
    case screen

    static func screenValue(_ id: UInt32) -> String { "screen:\(id)" }

    static func screenID(from value: String) -> UInt32? {
        guard value.hasPrefix("screen:") else { return nil }
        return UInt32(value.dropFirst("screen:".count))
    }
}
