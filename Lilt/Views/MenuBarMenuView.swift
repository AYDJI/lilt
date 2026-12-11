import AppKit
import SwiftUI

struct MenuBarMenuView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Group {
                    if let image = model.activeArtwork {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.white.opacity(0.08))
                            Image(systemName: "music.note")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.activeTrack?.displayTitle ?? "Nothing playing")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text(model.activeTrack?.displayArtist ?? "Start a song in Apple Music or Spotify")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            Divider()

            Toggle("Show desktop lyrics", isOn: Binding(
                get: { model.settings.overlayEnabled },
                set: { model.settings.overlayEnabled = $0 }
            ))
            .toggleStyle(.switch)

            Toggle("Click-through overlay", isOn: Binding(
                get: { model.settings.clickThrough },
                set: { model.settings.clickThrough = $0 }
            ))
            .toggleStyle(.switch)

            Picker("Preset", selection: Binding(
                get: { model.settings.animationPreset },
                set: { model.settings.animationPreset = $0 }
            )) {
                ForEach(AnimationPreset.allCases) { preset in
                    Text(preset.name).tag(preset)
                }
            }
            .pickerStyle(.menu)

            HStack {
                Button("Open Lilt") {
                    NSApp.activate(ignoringOtherApps: true)
                    for window in NSApp.windows where window.canBecomeMain {
                        window.makeKeyAndOrderFront(nil)
                        break
                    }
                }
                Spacer()
                Button("Quit") {
                    NSApp.terminate(nil)
                }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 300)
    }
}
