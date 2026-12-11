import Foundation

struct LyricWord: Identifiable, Equatable {
    let id: Int
    let text: String
    let start: TimeInterval
    let end: TimeInterval

    var duration: TimeInterval { max(0.01, end - start) }
}

struct LyricLine: Identifiable, Equatable {
    let id: Int
    let start: TimeInterval
    /// End of the entire line display window (usually the next line's start).
    let end: TimeInterval
    /// End of the sung portion. May be earlier than `end` during instrumental holds.
    let singEnd: TimeInterval
    let text: String
    let words: [LyricWord]
    let hasWordTimings: Bool

    var duration: TimeInterval { max(0.01, end - start) }

    func wordProgress(at time: TimeInterval) -> Double {
        guard singEnd > start else { return time >= start ? 1 : 0 }
        return ((time - start) / (singEnd - start)).clamped(to: 0...1)
    }

    func appearanceProgress(at time: TimeInterval, lineTransitionDuration: Double = 0.38) -> Double {
        let duration = max(0.12, lineTransitionDuration)
        return ((time - start) / duration).clamped(to: 0...1)
    }
}

struct LyricsTimeline: Equatable {
    var lines: [LyricLine]
    var isSynced: Bool
    var isInstrumental: Bool
    var duration: TimeInterval
    var sourceLabel: String

    static let empty = LyricsTimeline(
        lines: [],
        isSynced: false,
        isInstrumental: false,
        duration: 0,
        sourceLabel: ""
    )

    var isEmpty: Bool { lines.isEmpty && !isInstrumental }

    func activeIndex(at time: TimeInterval) -> Int? {
        guard !lines.isEmpty else { return nil }
        var low = 0
        var high = lines.count - 1
        var result: Int?
        while low <= high {
            let mid = (low + high) / 2
            if lines[mid].start <= time + 0.001 {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return result
    }

    func activeLine(at time: TimeInterval) -> LyricLine? {
        activeIndex(at: time).map { lines[$0] }
    }

    func line(at index: Int) -> LyricLine? {
        guard lines.indices.contains(index) else { return nil }
        return lines[index]
    }

    func upcomingLines(after index: Int, count: Int) -> [LyricLine] {
        guard count > 0 else { return [] }
        let start = index + 1
        guard start < lines.count else { return [] }
        let end = min(lines.count, start + count)
        return Array(lines[start..<end])
    }
}

enum LyricsTimelineBuilder {
    struct RawLine {
        var start: TimeInterval
        var end: TimeInterval?
        var text: String
        var wordStarts: [TimeInterval]?
    }

    /// Builds a playable timeline from parsed LRC entries.
    static func timeline(
        rawLines: [RawLine],
        duration: TimeInterval,
        isSynced: Bool,
        sourceLabel: String
    ) -> LyricsTimeline {
        var sorted = rawLines
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.start < $1.start }

        // Keep the first line when a provider emits duplicate timestamps.
        var unique: [RawLine] = []
        for line in sorted {
            if let last = unique.last, abs(last.start - line.start) < 0.03 {
                continue
            }
            unique.append(line)
        }
        sorted = unique
        guard !sorted.isEmpty else {
            return LyricsTimeline(lines: [], isSynced: isSynced, isInstrumental: false,
                                  duration: duration, sourceLabel: sourceLabel)
        }

        var lines: [LyricLine] = []
        lines.reserveCapacity(sorted.count)

        for index in sorted.indices {
            let raw = sorted[index]
            let nextStart = index + 1 < sorted.count ? sorted[index + 1].start : nil
            let hardEnd: TimeInterval
            if let nextStart, nextStart > raw.start + 0.05 {
                hardEnd = nextStart
            } else if duration > raw.start + 0.5 {
                hardEnd = duration
            } else {
                hardEnd = raw.start + 6
            }

            let provisionalSingEnd: TimeInterval
            if raw.wordStarts?.isEmpty == false {
                let lastStart = raw.wordStarts!.last ?? raw.start
                provisionalSingEnd = min(hardEnd, lastStart + max(0.5, min(1.4, Double(raw.text.count) * 0.09)))
            } else {
                let estimated = raw.start + estimatedSingDuration(for: raw.text)
                provisionalSingEnd = min(hardEnd, max(raw.start + 0.6, estimated))
            }

            let words: [LyricWord]
            if let starts = raw.wordStarts, starts.count > 0 {
                words = enhancedWords(
                    text: raw.text,
                    lineStart: raw.start,
                    starts: starts,
                    lineEnd: hardEnd,
                    lastWordEnd: provisionalSingEnd
                )
            } else {
                words = standardWords(text: raw.text, lineStart: raw.start, singEnd: provisionalSingEnd)
            }

            let singEnd = max(raw.start + 0.2, words.map(\.end).max() ?? provisionalSingEnd)
            lines.append(
                LyricLine(
                    id: index,
                    start: raw.start,
                    end: max(hardEnd, raw.start + 0.6),
                    singEnd: min(max(singEnd, raw.start + 0.3), max(hardEnd, raw.start + 0.3)),
                    text: raw.text,
                    words: words,
                    hasWordTimings: raw.wordStarts?.isEmpty == false
                )
            )
        }

        return LyricsTimeline(
            lines: lines,
            isSynced: isSynced,
            isInstrumental: false,
            duration: duration,
            sourceLabel: sourceLabel
        )
    }

    static func instrumental(duration: TimeInterval, sourceLabel: String) -> LyricsTimeline {
        LyricsTimeline(lines: [], isSynced: true, isInstrumental: true,
                       duration: duration, sourceLabel: sourceLabel)
    }

    static func fromPlainText(_ text: String, duration: TimeInterval, sourceLabel: String) -> LyricsTimeline {
        let rawLines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { line in
                guard !line.isEmpty else { return false }
                if line.hasPrefix("[") && line.hasSuffix("]") { return false }
                return true
            }
        guard !rawLines.isEmpty else {
            return LyricsTimeline(lines: [], isSynced: false, isInstrumental: false,
                                  duration: duration, sourceLabel: sourceLabel)
        }

        let start = duration > 12 ? min(5.5, duration * 0.05) : 0.8
        let usable: Double
        if duration > start + 3 {
            usable = max(Double(rawLines.count) * 1.4, duration - start - 1.6)
        } else {
            usable = Double(rawLines.count) * 4.0
        }
        let weights = rawLines.map { max(1.0, Double($0.count)) }
        let totalWeight = weights.reduce(0, +)

        var raw: [RawLine] = []
        var cursor = start
        for (index, line) in rawLines.enumerated() {
            let portion = usable * (weights[index] / totalWeight)
            let lineDuration = max(1.3, portion)
            var end = cursor + lineDuration
            if index == rawLines.count - 1 {
                end = max(cursor + 2.0, duration > cursor ? duration : cursor + 2.0)
            }
            raw.append(RawLine(start: cursor, end: end, text: line, wordStarts: nil))
            cursor += lineDuration
        }

        var timeline = timeline(
            rawLines: raw,
            duration: duration > 0 ? max(duration, cursor) : cursor,
            isSynced: false,
            sourceLabel: sourceLabel
        )
        timeline.isSynced = false
        return timeline
    }

    static func estimatedSingDuration(for text: String) -> TimeInterval {
        let characters = Double(text.count)
        return max(1.6, min(9.5, 0.55 + characters * 0.145))
    }

    static func standardWords(text: String, lineStart: TimeInterval, singEnd: TimeInterval) -> [LyricWord] {
        let tokens = text
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return [] }
        let total = max(0.4, singEnd - lineStart)
        let lead = min(0.10, total * 0.04)
        let usable = max(0.3, total - lead)
        let weights = tokens.map { token -> Double in
            var weight = Double(token.count)
            if let last = token.last, ",.;:!?…—".contains(last) { weight += 1.2 }
            if let first = token.first, "\"“'‘([{".contains(first) { weight += 0.2 }
            return max(1, weight)
        }
        let totalWeight = weights.reduce(0, +)
        var words: [LyricWord] = []
        var cursor = lineStart + lead
        for (index, token) in tokens.enumerated() {
            let duration = index == tokens.count - 1
                ? max(0.1, singEnd - cursor)
                : usable * (weights[index] / totalWeight)
            let end = index == tokens.count - 1
                ? max(cursor + 0.1, singEnd)
                : min(singEnd, cursor + duration)
            words.append(LyricWord(id: index, text: token, start: cursor, end: max(end, cursor + 0.05)))
            cursor = cursor + duration
        }
        return words
    }

    private static func enhancedWords(
        text: String,
        lineStart: TimeInterval,
        starts: [TimeInterval],
        lineEnd: TimeInterval,
        lastWordEnd: TimeInterval
    ) -> [LyricWord] {
        let tokens = text
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return [] }

        let useCount = min(tokens.count, starts.count)
        var words: [LyricWord] = []
        for index in 0..<useCount {
            let start = max(lineStart, starts[index])
            let next = index + 1 < useCount ? max(start + 0.05, starts[index + 1]) : nil
            let end: TimeInterval
            if let next {
                end = min(next, lineEnd)
            } else {
                end = max(start + 0.2, min(lineEnd, lastWordEnd))
            }
            words.append(LyricWord(id: index, text: tokens[index], start: start, end: end))
        }

        if useCount < tokens.count {
            // Some providers only tag the first word of a phrase. Let the
            // remaining words follow at a natural cadence.
            var cursor = words.last?.end ?? lineStart
            let remaining = tokens[useCount...]
            let span = max(0.4, lastWordEnd - cursor)
            let portion = span / Double(max(1, remaining.count))
            for (offset, token) in remaining.enumerated() {
                let start = cursor
                let end = offset == remaining.count - 1 ? lastWordEnd : start + portion
                words.append(LyricWord(id: useCount + offset, text: token,
                                       start: start, end: max(start + 0.05, end)))
                cursor = end
            }
        }

        return words
    }
}
