import AppKit
import SwiftUI

@MainActor
final class OverlayWindowController: NSObject {
    private struct ManagedWindow {
        let id: String
        let screenID: UInt32?
        let panel: OverlayPanel
        let hostingView: NSHostingView<AnyView>
    }

    private weak var model: AppModel?
    private var windows: [ManagedWindow] = []
    private var observers: [NSObjectProtocol] = []
    private var isApplyingFrame = false

    func install(model: AppModel) {
        self.model = model
        observeScreens()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func update() {
        guard let model else { return }
        // Avoid creating overlay windows until there's something real to show.
        guard model.settings.overlayEnabled, model.activeTrack != nil else {
            hideAllWindows()
            return
        }
        rebuildWindows()
        updateVisuals()
    }

    private func hideAllWindows() {
        for managed in windows {
            managed.panel.orderOut(nil)
        }
    }

    func updateVisuals() {
        guard let model else { return }
        let visible = model.overlayShouldBeVisible

        for managed in windows {
            let panel = managed.panel
            panel.level = OverlayLevel.desktop
            panel.ignoresMouseEvents = model.settings.clickThrough
            panel.isMovableByWindowBackground = !model.settings.clickThrough
            panel.hasShadow = false
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.alphaValue = CGFloat(model.settings.opacity.clamped(to: 0.2...1.0))

            panel.collectionBehavior = desktopCollectionBehavior

            applyFrame(for: managed)

            if visible {
                if !panel.isVisible {
                    panel.orderFrontRegardless()
                }
            } else {
                if panel.isVisible {
                    panel.orderOut(nil)
                }
            }
        }
    }

    // MARK: - Windows

    private func rebuildWindows() {
        guard let model else { return }
        let targets = resolveTargets(for: model.settings)
        let desiredIDs = Set(targets.map(\.id))

        // Remove stale windows.
        for managed in windows where !desiredIDs.contains(managed.id) {
            managed.panel.orderOut(nil)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didMoveNotification, object: managed.panel)
        }
        windows.removeAll { !desiredIDs.contains($0.id) }

        for target in targets {
            if let index = windows.firstIndex(where: { $0.id == target.id }) {
                // Keep, but ensure screen association is still correct.
                let panel = windows[index].panel
                if panel.screen != target.screen {
                    isApplyingFrame = true
                    panel.setFrame(frame(for: target.screen, settings: model.settings), display: true)
                    isApplyingFrame = false
                }
                continue
            }
            let panel = makePanel()
            let hosting = NSHostingView(rootView: AnyView(OverlayRootView(model: model)))
            hosting.sizingOptions = []
            hosting.translatesAutoresizingMaskIntoConstraints = false

            let container = NSView(frame: panel.contentView?.bounds ?? .zero)
            container.autoresizingMask = [.width, .height]
            container.wantsLayer = true
            container.layer?.backgroundColor = NSColor.clear.cgColor
            container.addSubview(hosting)
            NSLayoutConstraint.activate([
                hosting.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                hosting.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                hosting.topAnchor.constraint(equalTo: container.topAnchor),
                hosting.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
            panel.contentView = container

            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowDidMove(_:)),
                name: NSWindow.didMoveNotification,
                object: panel
            )

            let managed = ManagedWindow(id: target.id, screenID: target.screenID, panel: panel, hostingView: hosting)
            windows.append(managed)
            isApplyingFrame = true
            panel.setFrame(frame(for: target.screen, settings: model.settings), display: true)
            isApplyingFrame = false
        }
    }

    private func makePanel() -> OverlayPanel {
        let panel = OverlayPanel(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 320),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.worksWhenModal = true
        panel.animationBehavior = .none
        panel.level = OverlayLevel.desktop
        panel.collectionBehavior = desktopCollectionBehavior
        panel.ignoresMouseEvents = false
        panel.isMovable = false
        panel.acceptsMouseMovedEvents = false
        return panel
    }

    private func observeScreens() {
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.update() }
        })

        // Re-apply on space changes; some levels can get quirky across Spaces.
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.updateVisuals() }
        })
    }

    // MARK: - Layout

    private struct Target {
        let id: String
        let screen: NSScreen
        let screenID: UInt32?
    }

    private func resolveTargets(for settings: AppSettings) -> [Target] {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return [] }

        switch settings.displaySelection {
        case DisplayTarget.all.rawValue:
            return screens.map { screen in
                let id = screen.displayID
                return Target(id: "screen-\(id ?? 0)-\(screen.frame.origin.x)", screen: screen, screenID: id)
            }
        case DisplayTarget.active.rawValue:
            let screen = activeScreen() ?? NSScreen.main ?? screens[0]
            let id = screen.displayID
            return [Target(id: "active", screen: screen, screenID: id)]
        default:
            // main or specific screen
            if let screenID = DisplayTarget.screenID(from: settings.displaySelection),
               let screen = screens.first(where: { $0.displayID == screenID }) {
                return [Target(id: "screen-\(screenID)", screen: screen, screenID: screenID)]
            }
            // "Main display" means the primary display (the one with the
            // menu bar), not whichever screen owns the key window right now.
            let screen = screens.first ?? NSScreen.main ?? screens[0]
            let id = screen.displayID
            return [Target(id: "main", screen: screen, screenID: id)]
        }
    }

    private func activeScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
    }

    private func frame(for screen: NSScreen, settings: AppSettings) -> NSRect {
        let visible = screen.visibleFrame
        let width = min(settings.clampedOverlayWidth, visible.width - 40)
        let height = overlayHeight(for: settings)
        let xNorm = settings.positionX.clamped(to: 0.08...0.92)
        let yNorm = settings.positionY.clamped(to: 0.08...0.92)

        let centerX = visible.minX + visible.width * xNorm
        let centerY = visible.minY + visible.height * yNorm

        var frame = NSRect(
            x: centerX - width / 2,
            y: centerY - height / 2,
            width: width,
            height: height
        )

        // Clamp fully on-screen.
        if frame.width > visible.width { frame.size.width = visible.width }
        if frame.height > visible.height { frame.size.height = visible.height }
        if frame.minX < visible.minX { frame.origin.x = visible.minX }
        if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - frame.width }
        if frame.minY < visible.minY { frame.origin.y = visible.minY }
        if frame.maxY > visible.maxY { frame.origin.y = visible.maxY - frame.height }
        return frame.integral
    }

    private func overlayHeight(for settings: AppSettings) -> CGFloat {
        let base = settings.clampedFontSize
        let line = base * Typography.lineHeightFactor(settings)
        let isPoster = settings.resolvedPreset.style.stackedWords
        let upcoming = settings.showUpcomingLines && !isPoster ? CGFloat(settings.clampedLineCount) : 0
        let upcomingBlock = upcoming * max(22, base * 0.58) * 1.25
        let header: CGFloat = 54
        let padding: CGFloat = 96
        if isPoster {
            return max(240, header + line * 3.5 + padding)
        }
        return max(180, header + line * 1.9 + upcomingBlock + padding)
    }

    private func applyFrame(for managed: ManagedWindow) {
        guard let model else { return }
        guard let screen = managed.panel.screen ?? screen(for: managed) else { return }
        let newFrame = frame(for: screen, settings: model.settings)
        let current = managed.panel.frame
        let sizeChanged = abs(current.width - newFrame.width) > 2 || abs(current.height - newFrame.height) > 2
        let positionChanged = abs(current.midX - newFrame.midX) > 2 || abs(current.midY - newFrame.midY) > 2
        guard sizeChanged || positionChanged else { return }
        isApplyingFrame = true
        managed.panel.setFrame(newFrame, display: true)
        isApplyingFrame = false
    }

    private func screen(for managed: ManagedWindow) -> NSScreen? {
        if let screenID = managed.screenID {
            return NSScreen.screens.first(where: { $0.displayID == screenID })
        }
        return NSScreen.main
    }

    private var desktopCollectionBehavior: NSWindow.CollectionBehavior {
        [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    }

    // MARK: - Drag persistence

    @objc private func windowDidMove(_ notification: Notification) {
        guard !isApplyingFrame, let model else { return }
        guard !model.settings.clickThrough else { return }
        guard let panel = notification.object as? NSPanel else { return }
        guard let screen = panel.screen ?? NSScreen.main else { return }

        let visible = screen.visibleFrame
        let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        let x = ((center.x - visible.minX) / visible.width).clamped(to: 0.08...0.92)
        let y = ((center.y - visible.minY) / visible.height).clamped(to: 0.08...0.92)

        // Avoid feedback loops from tiny moves.
        if abs(x - model.settings.positionX) < 0.002 && abs(y - model.settings.positionY) < 0.002 {
            return
        }
        isApplyingFrame = true
        model.settings.positionX = x
        model.settings.positionY = y
        isApplyingFrame = false
    }
}

