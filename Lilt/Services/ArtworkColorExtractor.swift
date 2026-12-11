import AppKit
import SwiftUI

/// Pulls a small palette from artwork so the overlay can feel like it belongs
/// to the song. All work stays on-device.
struct ArtworkPalette: Equatable {
    var primary: RGBA
    var secondary: RGBA
    var background: RGBA
    var isLight: Bool

    static let neutral = ArtworkPalette(
        primary: RGBA(hex: 0xFF8A66),
        secondary: RGBA(hex: 0xD8C7B0),
        background: RGBA(hex: 0x17110D),
        isLight: false
    )
}

enum ArtworkColorExtractor {
    static func palette(from image: NSImage?) -> ArtworkPalette {
        guard let image else { return .neutral }
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return .neutral
        }
        return palette(from: cg)
    }

    static func palette(from cg: CGImage) -> ArtworkPalette {
        let width = 48
        let height = 48
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return .neutral
        }
        context.interpolationQuality = .medium
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))

        var buckets: [Bucket] = Array(repeating: Bucket(), count: 12)
        var totalLuminance: Double = 0
        var sampleCount: Double = 0

        for y in 0..<height {
            for x in 0..<width {
                let index = (y * width + x) * 4
                let alpha = Double(bytes[index + 3]) / 255
                if alpha < 0.2 { continue }
                let red = Double(bytes[index]) / 255
                let green = Double(bytes[index + 1]) / 255
                let blue = Double(bytes[index + 2]) / 255
                let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
                let saturation = Self.saturation(r: red, g: green, b: blue)
                let hue = Self.hue(r: red, g: green, b: blue)
                let bucketIndex = min(11, Int(hue / 30))
                buckets[bucketIndex].count += 1
                buckets[bucketIndex].r += red
                buckets[bucketIndex].g += green
                buckets[bucketIndex].b += blue
                buckets[bucketIndex].saturation += saturation
                buckets[bucketIndex].luminance += luminance
                totalLuminance += luminance
                sampleCount += 1
            }
        }

        guard sampleCount > 0 else { return .neutral }
        let averageLuminance = totalLuminance / sampleCount
        let isLight = averageLuminance > 0.58

        let ranked = buckets.enumerated().compactMap { index, bucket -> Candidate? in
            guard bucket.count > 8 else { return nil }
            let count = Double(bucket.count)
            let color = RGBA(red: bucket.r / count, green: bucket.g / count, blue: bucket.b / count)
            let sat = bucket.saturation / count
            let lum = bucket.luminance / count
            let score = count * (0.65 + sat * 1.4) * (0.75 + (1 - abs(lum - 0.52)))
            return Candidate(index: index, color: color, saturation: sat, luminance: lum, score: score)
        }.sorted { $0.score > $1.score }

        let primary = ranked.first?.color ?? (isLight ? RGBA(hex: 0xB54A32) : RGBA(hex: 0xFF8A66))
        let secondary = ranked.dropFirst().first(where: { abs($0.color.luminance - primary.luminance) > 0.08 })?.color
            ?? (isLight ? RGBA(hex: 0x5A4D41) : RGBA(hex: 0xD8C7B0))

        let primaryAdjusted = primary.isLight && !isLight
            ? primary.mixed(with: .white, amount: 0.08)
            : primary
        let background = isLight
            ? primaryAdjusted.mixed(with: .white, amount: 0.82)
            : primaryAdjusted.mixed(with: .black, amount: 0.82)

        return ArtworkPalette(
            primary: primaryAdjusted,
            secondary: secondary,
            background: background,
            isLight: isLight
        )
    }

    private struct Bucket {
        var count: Int = 0
        var r: Double = 0
        var g: Double = 0
        var b: Double = 0
        var saturation: Double = 0
        var luminance: Double = 0
    }

    private struct Candidate {
        var index: Int
        var color: RGBA
        var saturation: Double
        var luminance: Double
        var score: Double
    }

    private static func saturation(r: Double, g: Double, b: Double) -> Double {
        let maxValue = max(r, g, b)
        let minValue = min(r, g, b)
        guard maxValue > 0 else { return 0 }
        return (maxValue - minValue) / maxValue
    }

    private static func hue(r: Double, g: Double, b: Double) -> Double {
        let maxValue = max(r, g, b)
        let minValue = min(r, g, b)
        let delta = maxValue - minValue
        guard delta > 0.0001 else { return 0 }
        let raw: Double
        if maxValue == r {
            raw = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
        } else if maxValue == g {
            raw = ((b - r) / delta) + 2
        } else {
            raw = ((r - g) / delta) + 4
        }
        let hue = raw * 60
        return hue < 0 ? hue + 360 : hue
    }
}

extension View {
    func liltOverlayShadow(_ color: Color, radius: CGFloat = 18) -> some View {
        shadow(color: color.opacity(0.45), radius: radius, x: 0, y: 0)
            .shadow(color: color.opacity(0.18), radius: radius * 2.4, x: 0, y: 0)
    }
}
