import AppKit
import SwiftUI

// A borderless, click-through panel that floats above everything (including
// full-screen apps and other Spaces) so the fly-by is genuinely impossible to
// miss without ever stealing focus or blocking input to whatever's underneath.
private final class FlyByPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FlyByOverlay {
    static let shared = FlyByOverlay()
    private init() {}

    private var panel: FlyByPanel?
    private var closeWorkItem: DispatchWorkItem?

    /// Plays a single fly-by pass on the active screen. Calls to `show` while
    /// a pass is already running are ignored so triggers can't stack windows.
    func show(bannerText: String? = nil) {
        guard panel == nil else { return }
        guard let screen = NSScreen.main else { return }

        let size  = Config.flyBySize
        let speed = Config.flyBySpeed
        let text  = bannerText ?? Config.flyByBannerText

        let panel = FlyByPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        panel.isOpaque              = false
        panel.backgroundColor       = .clear
        panel.hasShadow             = false
        panel.ignoresMouseEvents    = true
        panel.level                 = .screenSaver
        panel.collectionBehavior    = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate     = false
        panel.setFrame(screen.frame, display: false)

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startTime = Date()
        let view = FlyByOverlayView(
            screenSize: screen.frame.size,
            sizeScale: size,
            crossingDuration: speed,
            bannerText: text,
            reduceMotion: reduceMotion,
            startTime: startTime
        )
        panel.contentView = NSHostingView(rootView: view)

        panel.orderFrontRegardless()
        self.panel = panel

        let total = reduceMotion ? 6.0 : speed + 0.9
        let work = DispatchWorkItem { [weak self] in self?.dismiss() }
        closeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + total, execute: work)

        // Sound derives its own elapsed time from `startTime` — the same
        // clock the view uses — rather than reading state back out of the
        // SwiftUI view, so picture and pan stay in sync with no shared state.
        if Config.flyBySoundEnabled {
            FlyBySound.shared.play(duration: speed) {
                reduceMotion ? 0.5 : FlyByMotion.normalizedX(
                    elapsed: Date().timeIntervalSince(startTime),
                    duration: speed
                )
            }
        }
    }

    private func dismiss() {
        closeWorkItem?.cancel()
        closeWorkItem = nil
        FlyBySound.shared.stop()
        panel?.orderOut(nil)
        panel = nil
    }
}
