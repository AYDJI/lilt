import AppKit
import SwiftUI

@main
struct LiltApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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
            CommandGroup(replacing: .appTermination) {
                Button("Quit Lilt") {
                    TerminationGate.shared.allow()
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            }
            CommandMenu("Lyrics") {
                Button(model.settings.overlayEnabled ? "Hide Lyrics" : "Show Lyrics") {
                    model.toggleOverlay()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Button(model.settings.clickThrough ? "Enable Lyric Dragging" : "Make Lyrics Click-Through") {
                    model.toggleClickThrough()
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Divider()

                Button("Next Animation Preset") {
                    model.cyclePreset()
                }
                .keyboardShortcut("]", modifiers: [.command, .option])

                Button("Reset Lyrics Position") {
                    model.settings.resetPosition()
                }

                Divider()

                Button("Refresh Now Playing") {
                    model.refreshNowPlaying()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }
        }
    }
}
