import AppKit
import CoreGraphics
import Foundation

enum DemoContent {
    static let track = Track(
        title: "Ember & Echo",
        artist: "Lilt Studio",
        album: "Field Notes",
        duration: 49,
        artworkIdentifier: "lilt.demo.artwork"
    )

    static let lrc = """
    [00:01.20]we were embers in the rain
    [00:04.80]learning how to burn again
    [00:08.60]every echo found a name
    [00:12.40]and the night forgot to end
    [00:17.00]so leave a little light on
    [00:20.60]for the ones still on their way
    [00:24.40]every quiet room remembers
    [00:28.10]how the morning learns to stay
    [00:33.00]hold the falling note
    [00:36.40]let it turn to gold
    [00:40.20]we are embers, embers, embers
    [00:44.00]and the dark is letting go
    """

    static let previewLRC = """
    [00:00.60]every quiet room remembers
    [00:04.00]how the morning learns to stay
    [00:07.50]hold the falling note
    [00:10.50]let it turn to gold
    """

    static var timeline: LyricsTimeline {
        LRCParser.parse(lrc, duration: track.duration, sourceLabel: "Demo")?.timeline ?? .empty
    }

    static var previewTimeline: LyricsTimeline {
        LRCParser.parse(previewLRC, duration: 14, sourceLabel: "Preview")?.timeline ?? .empty
    }

    static var previewPosition: TimeInterval {
        let phase = Date().timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 14)
        return 5.1 + min(phase * 0.5, 2.2)
    }

    static var artwork: NSImage {
        DemoArtwork.shared.image
    }
}

enum DemoArtwork {
    static let shared = DemoArtworkCache()

    final class DemoArtworkCache {
        private var cached: NSImage?
        private let lock = NSLock()

        var image: NSImage {
            lock.lock()
            defer { lock.unlock() }
            if let cached { return cached }
            let image = Self.render(size: CGSize(width: 1200, height: 1200))
            cached = image
            return image
        }

        private static func render(size: CGSize) -> NSImage {
            let image = NSImage(size: size)
            image.lockFocus()
            defer { image.unlockFocus() }

            guard let context = NSGraphicsContext.current?.cgContext else { return image }
            let width = size.width
            let height = size.height
            let rect = CGRect(origin: .zero, size: size)

            context.setFillColor(NSColor(srgbRed: 0.07, green: 0.05, blue: 0.04, alpha: 1).cgColor)
            context.fill(rect)

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let glowColors = [
                NSColor(srgbRed: 1.0, green: 0.43, blue: 0.22, alpha: 0.88).cgColor,
                NSColor(srgbRed: 0.72, green: 0.22, blue: 0.10, alpha: 0.35).cgColor,
                NSColor(srgbRed: 0.07, green: 0.05, blue: 0.04, alpha: 0).cgColor
            ] as CFArray
            if let locations = [CGFloat]?.some([0, 0.42, 1]),
               let gradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: locations) {
                context.drawRadialGradient(
                    gradient,
                    startCenter: CGPoint(x: width * 0.70, y: height * 0.64),
                    startRadius: 10,
                    endCenter: CGPoint(x: width * 0.68, y: height * 0.62),
                    endRadius: width * 0.72,
                    options: [.drawsAfterEndLocation]
                )
            }

            let coolColors = [
                NSColor(srgbRed: 0.89, green: 0.73, blue: 0.48, alpha: 0.35).cgColor,
                NSColor(srgbRed: 0.05, green: 0.04, blue: 0.03, alpha: 0).cgColor
            ] as CFArray
            let coolLocations: [CGFloat] = [0, 1]
            if let cool = CGGradient(colorsSpace: colorSpace, colors: coolColors,
                                     locations: coolLocations) {
                context.drawRadialGradient(
                    cool,
                    startCenter: CGPoint(x: width * 0.15, y: height * 0.16),
                    startRadius: 4,
                    endCenter: CGPoint(x: width * 0.15, y: height * 0.16),
                    endRadius: width * 0.55,
                    options: []
                )
            }

            // Concentric editorial rings.
            context.setLineWidth(width * 0.0028)
            for index in 0..<4 {
                let radius = width * (0.18 + CGFloat(index) * 0.075)
                context.setStrokeColor(NSColor(srgbRed: 0.96, green: 0.88, blue: 0.75,
                                               alpha: 0.28 - CGFloat(index) * 0.04).cgColor)
                context.strokeEllipse(in: CGRect(
                    x: width * 0.06 - radius * 0.15,
                    y: height * 0.04 - radius * 0.15,
                    width: radius * 2,
                    height: radius * 2
                ))
            }

            // Ember disc.
            let discRect = CGRect(x: width * 0.58, y: height * 0.44, width: width * 0.25, height: width * 0.25)
            context.setFillColor(NSColor(srgbRed: 0.98, green: 0.76, blue: 0.46, alpha: 0.95).cgColor)
            context.fillEllipse(in: discRect)
            context.setFillColor(NSColor(srgbRed: 1, green: 0.92, blue: 0.79, alpha: 0.55).cgColor)
            context.fillEllipse(in: discRect.insetBy(dx: width * 0.075, dy: width * 0.075))

            // Grain.
            var generator = SplitMix64(seed: 0xC0FFEE)
            for _ in 0..<14_000 {
                let x = CGFloat(generator.nextUnit()) * width
                let y = CGFloat(generator.nextUnit()) * height
                let alpha = CGFloat(generator.nextUnit()) * 0.055
                context.setFillColor(NSColor(white: generator.nextUnit() > 0.5 ? 1 : 0, alpha: alpha).cgColor)
                context.fill(CGRect(x: x, y: y, width: 1.6, height: 1.6))
            }

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .left
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: width * 0.035, weight: .semibold),
                .foregroundColor: NSColor(srgbRed: 0.97, green: 0.91, blue: 0.81, alpha: 0.9),
                .paragraphStyle: paragraph,
                .kern: width * 0.0007
            ]
            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: width * 0.022, weight: .medium),
                .foregroundColor: NSColor(srgbRed: 0.97, green: 0.91, blue: 0.81, alpha: 0.48),
                .paragraphStyle: paragraph,
                .kern: width * 0.001
            ]
            NSString(string: "EMBER & ECHO").draw(
                at: CGPoint(x: width * 0.08, y: height * 0.10),
                withAttributes: titleAttrs
            )
            NSString(string: "LILT STUDIO  ·  FIELD NOTES").draw(
                at: CGPoint(x: width * 0.08, y: height * 0.065),
                withAttributes: subtitleAttrs
            )

            return image
        }
    }
}

private struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
