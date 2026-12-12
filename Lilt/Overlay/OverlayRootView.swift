import SwiftUI

struct OverlayRootView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let _ = tick
        let position = model.displayPosition
        ZStack {
            Color.clear
            LyricsStageView(
                track: model.activeTrack,
                timeline: model.activeTimeline,
                lyricsState: model.activeLyricsState,
                position: position,
                isPlaying: model.isPlaying,
                settings: model.settings,
                artworkPalette: model.artworkPalette,
                showsTrackInfo: shouldShowTrackInfo,
                compact: false
            )
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .overlay(alignment: .topLeading) {
                if model.settings.clickThrough == false {
                    dragHint
                        .padding(12)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }

    /// Poster is a still stack between words, so it listens to the per-word
    /// clock. Reading both ticks would invalidate this whole tree at 15 fps.
    private var tick: Int {
        model.settings.resolvedPreset.style.stackedWords
            ? model.posterTick
            : model.displayTick
    }

    private var shouldShowTrackInfo: Bool {
        switch model.settings.showTrackInfo {
        case .always:
            return true
        case .never:
            return false
        case .auto:
            let position = model.displayPosition
            let hasActive = model.activeTimeline.activeLine(at: position) != nil
            if model.activeTimeline.isInstrumental { return true }
            if !model.activeTimeline.isEmpty && hasActive { return false }
            return true
        }
    }

    private var dragHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.system(size: 9, weight: .semibold))
            Text("Drag to position")
                .font(.system(size: 10, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.42))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.black.opacity(0.18), in: Capsule())
        .opacity(0.8)
        .accessibilityHidden(true)
    }
}
