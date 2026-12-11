import SwiftUI

@main
struct LiltApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Lilt") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 980, minHeight: 700)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandMenu("Overlay") {
                Button(model.settings.overlayEnabled ? "Hide Overlay" : "Show Overlay") {
                    model.toggleOverlay()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Button(model.settings.clickThrough ? "Enable Overlay Dragging" : "Make Overlay Click-Through") {
                    model.toggleClickThrough()
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Divider()

                Button("Next Animation Preset") {
                    model.cyclePreset()
                }
                .keyboardShortcut("]", modifiers: [.command, .option])

                Button("Reset Overlay Position") {
                    model.settings.resetPosition()
                }

                Divider()

                Button("Refresh Now Playing") {
                    model.refreshNowPlaying()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }

        MenuBarExtra(isInserted: $model.settings.showMenuBarIcon) {
            MenuBarMenuView()
                .environmentObject(model)
        } label: {
            Label("Lilt", systemImage: model.settings.overlayEnabled ? "music.note.list" : "music.note")
        }
        .menuBarExtraStyle(.window)
    }
}
