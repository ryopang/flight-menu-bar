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

    // Both the panel and its NSHostingView are kept alive for the process's
    // lifetime instead of being recreated per pass. Two separate one-time
    // costs were measured as a stall on the animation's first frame:
    // registering a new .canJoinAllSpaces/.screenSaver panel with
    // WindowServer, and NSHostingView tearing down and rebuilding its
    // rendering pipeline (AttributeGraph, the TimelineView subscription)
    // whenever `contentView` is replaced with a brand-new hosting view.
    // Reusing both and only swapping `hostingView.rootView` avoids both.
    private var panel: FlyByPanel?
    private var hostingView: NSHostingView<FlyByOverlayView>?
    private var isShowingPass = false
    private var closeWorkItem: DispatchWorkItem?

    /// Runs one real (but invisible, via `isWarmUp`) pass through the exact
    /// `show()` path, so whatever one-time setup cost WindowServer/SwiftUI
    /// pay on first use happens now, silently, instead of live during the
    /// first real fly-by (leave-by alert or Preview).
    func warmUp() {
        FlyBySound.shared.warmUp()

        guard let screen = NSScreen.main, let (panel, hostingView) = panelAndHost(for: screen) else { return }

        hostingView.rootView = FlyByOverlayView(
            screenSize: screen.frame.size,
            sizeScale: Config.flyBySize,
            crossingDuration: Config.flyBySpeed,
            bannerText: Config.flyByBannerText,
            reduceMotion: false,
            startTime: Date(),
            isWarmUp: true
        )
        panel.orderFrontRegardless()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak panel] in
            panel?.orderOut(nil)
        }
    }

    /// Plays a single fly-by pass on the active screen. Calls to `show` while
    /// a pass is already running are ignored so triggers can't stack windows.
    func show(bannerText: String? = nil) {
        guard !isShowingPass else { return }
        guard let screen = NSScreen.main, let (panel, hostingView) = panelAndHost(for: screen) else { return }

        let size  = Config.flyBySize
        let speed = Config.flyBySpeed
        let text  = bannerText ?? Config.flyByBannerText

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let startTime = Date()
        hostingView.rootView = FlyByOverlayView(
            screenSize: screen.frame.size,
            sizeScale: size,
            crossingDuration: speed,
            bannerText: text,
            reduceMotion: reduceMotion,
            startTime: startTime
        )

        panel.orderFrontRegardless()
        isShowingPass = true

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

    /// True while a pass is on screen — lets callers (e.g. the Preview button)
    /// tell whether a `dismiss()` call would actually stop something.
    var isShowing: Bool { isShowingPass }

    /// Ends the current pass immediately, if one is showing. Safe to call
    /// even when nothing is on screen.
    func dismiss() {
        closeWorkItem?.cancel()
        closeWorkItem = nil
        FlyBySound.shared.stop()
        panel?.orderOut(nil)
        isShowingPass = false
    }

    /// Returns the (lazily created, persistent) panel and hosting view,
    /// resized to `screen`, or nil if there's no screen to show on.
    private func panelAndHost(for screen: NSScreen?) -> (FlyByPanel, NSHostingView<FlyByOverlayView>)? {
        guard let screen else { return nil }

        if let panel, let hostingView {
            panel.setFrame(screen.frame, display: false)
            return (panel, hostingView)
        }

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

        let placeholder = FlyByOverlayView(
            screenSize: screen.frame.size,
            sizeScale: 1.0,
            crossingDuration: 1.0,
            bannerText: "",
            reduceMotion: true,
            startTime: Date(),
            isWarmUp: true
        )
        let hostingView = NSHostingView(rootView: placeholder)
        panel.contentView = hostingView

        self.panel = panel
        self.hostingView = hostingView
        return (panel, hostingView)
    }
}
