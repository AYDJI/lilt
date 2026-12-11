import SwiftUI

/// A tiny wrapping layout used for lyric words. It keeps each word as its own
/// view so we can animate them independently.
struct FlowLayout: Layout {
    var alignment: HorizontalAlignment = .leading
    var horizontalSpacing: CGFloat = 10
    var verticalSpacing: CGFloat = 8

    struct Cache {
        var sizes: [CGSize] = []
        var rows: [[Int]] = []
        var rowSizes: [CGSize] = []
        var containerWidth: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(sizes: Array(repeating: .zero, count: subviews.count))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let maxWidth = proposal.width ?? 800
        layout(maxWidth: maxWidth, subviews: subviews, cache: &cache)
        let height = cache.rowSizes.reduce(CGFloat(0)) { partial, row in
            partial + row.height
        } + CGFloat(max(0, cache.rowSizes.count - 1)) * verticalSpacing
        let width = cache.rowSizes.map(\.width).max() ?? 0
        return CGSize(width: min(width, maxWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        layout(maxWidth: bounds.width, subviews: subviews, cache: &cache)

        var y = bounds.minY
        for (rowIndex, row) in cache.rows.enumerated() {
            let rowSize = cache.rowSizes[rowIndex]
            let xStart: CGFloat
            switch alignment {
            case .center:
                xStart = bounds.minX + (bounds.width - rowSize.width) / 2
            case .trailing:
                xStart = bounds.maxX - rowSize.width
            default:
                xStart = bounds.minX
            }

            var x = xStart
            for index in row {
                let size = cache.sizes[index]
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + horizontalSpacing
            }
            y += rowSize.height + verticalSpacing
        }
    }

    private func layout(maxWidth: CGFloat, subviews: Subviews, cache: inout Cache) {
        cache.containerWidth = maxWidth
        cache.sizes = subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            return CGSize(width: ceil(size.width), height: ceil(size.height))
        }

        cache.rows = []
        cache.rowSizes = []

        var currentRow: [Int] = []
        var currentWidth: CGFloat = 0
        var currentHeight: CGFloat = 0

        for index in subviews.indices {
            let size = cache.sizes[index]
            let proposedWidth = currentRow.isEmpty ? size.width : currentWidth + horizontalSpacing + size.width
            if !currentRow.isEmpty && proposedWidth > maxWidth {
                cache.rows.append(currentRow)
                cache.rowSizes.append(CGSize(width: currentWidth, height: currentHeight))
                currentRow = [index]
                currentWidth = size.width
                currentHeight = size.height
            } else {
                currentRow.append(index)
                currentWidth = proposedWidth
                currentHeight = max(currentHeight, size.height)
            }
        }

        if !currentRow.isEmpty {
            cache.rows.append(currentRow)
            cache.rowSizes.append(CGSize(width: currentWidth, height: currentHeight))
        }
    }
}
