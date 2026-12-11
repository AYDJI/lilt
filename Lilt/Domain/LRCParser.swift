import Foundation

enum LRCParser {
    struct ParseResult {
        var timeline: LyricsTimeline
        var offset: TimeInterval
        var metadata: [String: String]
    }

    private static let enhancedTagRegex = try! NSRegularExpression(
        pattern: #"<(\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?)>"#
    )

    static func parse(
        _ source: String,
        duration: TimeInterval,
        sourceLabel: String = "LRCLIB"
    ) -> ParseResult? {
        var offset: TimeInterval = 0
        var metadata: [String: String] = [:]
        var rawLines: [LyricsTimelineBuilder.RawLine] = []
        var parsedLength: TimeInterval = 0

        for rawLine in source.components(separatedBy: .newlines) {
            var remainder = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !remainder.isEmpty else { continue }

            var timestamps: [TimeInterval] = []
            var consumedTag = true

            while consumedTag, remainder.hasPrefix("[") {
                consumedTag = false
                guard let close = remainder.firstIndex(of: "]") else { break }
                let inside = String(remainder[remainder.index(after: remainder.startIndex)..<close])
                let after = String(remainder[remainder.index(after: close)...])
                    .trimmingCharacters(in: .whitespaces)

                if let time = parseTimestamp(inside) {
                    timestamps.append(time)
                    remainder = after
                    consumedTag = true
                } else if let equals = inside.firstIndex(of: ":") {
                    let key = String(inside[..<equals]).lowercased().trimmingCharacters(in: .whitespaces)
                    let value = String(inside[inside.index(after: equals)...]).trimmingCharacters(in: .whitespaces)
                    if key == "offset" {
                        if let ms = Double(value) { offset = ms / 1000 }
                    } else if key == "length" {
                        parsedLength = parseLength(value)
                        metadata[key] = value
                    } else if !key.isEmpty {
                        metadata[key] = value
                    }
                    remainder = after
                    consumedTag = true
                }
            }

            guard !timestamps.isEmpty else { continue }
            let enhanced = parseEnhancedText(remainder, lineStart: timestamps.first ?? 0, lineEnd: duration)
            let display = enhanced.displayText
            guard !display.isEmpty else { continue }

            let useWordTimings = timestamps.count == 1 && enhanced.starts.count > 1
            for timestamp in timestamps {
                rawLines.append(
                    LyricsTimelineBuilder.RawLine(
                        start: timestamp,
                        end: nil,
                        text: display,
                        wordStarts: useWordTimings ? enhanced.starts.map { max(timestamp, $0) } : nil
                    )
                )
            }
        }

        guard !rawLines.isEmpty else { return nil }

        let applyOffset = { (time: TimeInterval) -> TimeInterval in
            max(0, time - offset)
        }

        for index in rawLines.indices {
            rawLines[index].start = applyOffset(rawLines[index].start)
            if let starts = rawLines[index].wordStarts {
                rawLines[index].wordStarts = starts.map(applyOffset)
            }
        }

        let effectiveDuration = duration > 0 ? duration : parsedLength
        let timeline = LyricsTimelineBuilder.timeline(
            rawLines: rawLines,
            duration: effectiveDuration,
            isSynced: true,
            sourceLabel: sourceLabel
        )
        guard !timeline.lines.isEmpty else { return nil }
        return ParseResult(timeline: timeline, offset: offset, metadata: metadata)
    }

    static func parseTimestamp(_ content: String) -> TimeInterval? {
        var value = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        value = value.replacingOccurrences(of: ",", with: ".")

        let components = value.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard components.count == 2 || components.count == 3 else { return nil }

        let secondsComponent: String
        var minutes: Double = 0
        var hours: Double = 0
        let minutesString: String
        if components.count == 3 {
            guard let h = Double(components[0]),
                  let m = Double(components[1]) else { return nil }
            hours = h
            minutes = m
            minutesString = components[1]
            secondsComponent = components[2]
        } else {
            minutesString = components[0]
            guard let m = Double(minutesString) else { return nil }
            minutes = m
            secondsComponent = components[1]
        }

        let secondParts = secondsComponent.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard let wholeSeconds = Double(secondParts[0]) else { return nil }
        guard wholeSeconds >= 0, wholeSeconds < 60 else { return nil }

        var fraction = 0.0
        if secondParts.count > 1 {
            let digits = secondParts[1]
            guard let raw = Double(digits) else { return nil }
            fraction = raw / pow(10, Double(digits.count))
        }
        _ = minutesString
        return max(0, hours * 3600 + minutes * 60 + wholeSeconds + fraction)
    }

    private static func parseLength(_ value: String) -> TimeInterval {
        let parts = value.split(separator: ":").map(String.init)
        if parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]) {
            return minutes * 60 + seconds
        }
        if parts.count == 3, let hours = Double(parts[0]), let minutes = Double(parts[1]), let seconds = Double(parts[2]) {
            return hours * 3600 + minutes * 60 + seconds
        }
        return 0
    }

    private struct EnhancedText {
        var displayText: String
        var starts: [TimeInterval]
    }

    /// Parses enhanced LRC tags (`<mm:ss.xx>`) and distributes any words in a
    /// tagged phrase evenly across that phrase's time window.
    private static func parseEnhancedText(
        _ text: String,
        lineStart: TimeInterval,
        lineEnd: TimeInterval
    ) -> EnhancedText {
        let nsText = text as NSString
        let matches = enhancedTagRegex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        guard !matches.isEmpty else {
            let tokens = normalizedTokens(text)
            return EnhancedText(displayText: tokens.joined(separator: " "), starts: [])
        }

        struct Segment {
            var start: TimeInterval?
            var text: String
        }
        var segments: [Segment] = []
        var cursor = 0
        var currentStart: TimeInterval?

        for match in matches {
            let beforeRange = NSRange(location: cursor, length: max(0, match.range.location - cursor))
            let before = nsText.substring(with: beforeRange)
            if !before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                segments.append(Segment(start: currentStart, text: before))
            }
            let tagContent = nsText.substring(with: match.range(at: 1))
            if let time = parseTimestamp(tagContent) {
                currentStart = time
            }
            cursor = match.range.location + match.range.length
        }

        if cursor < nsText.length {
            let tail = nsText.substring(from: cursor)
            if !tail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                segments.append(Segment(start: currentStart, text: tail))
            }
        }

        var display: [String] = []
        var starts: [TimeInterval] = []

        for index in segments.indices {
            let segment = segments[index]
            let tokens = normalizedTokens(segment.text)
            guard !tokens.isEmpty else { continue }
            let start = max(lineStart, segment.start ?? lineStart)
            let nextStart = segments.indices.contains(index + 1)
                ? segments[index + 1].start
                : lineEnd
            let end = max(start + 0.1, min(lineEnd > start ? lineEnd : start + 4, nextStart ?? (start + 4)))
            let weights = tokens.map { max(1.0, Double($0.count)) }
            let total = weights.reduce(0, +)
            var tokenCursor = start

            for (tokenIndex, token) in tokens.enumerated() {
                let portion = max(0.04, (end - start) * (weights[tokenIndex] / total))
                starts.append(tokenCursor)
                display.append(token)
                tokenCursor += portion
            }
        }

        return EnhancedText(displayText: display.joined(separator: " "), starts: starts)
    }

    private static func normalizedTokens(_ text: String) -> [String] {
        text
            .components(separatedBy: .whitespacesAndNewlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
