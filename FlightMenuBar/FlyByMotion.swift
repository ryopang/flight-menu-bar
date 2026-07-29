import Foundation

// Pure, deterministic motion math for the fly-by overlay, shared between the
// SwiftUI view (drawing) and the audio panner (FlyBySound). Both derive
// position from the same elapsed-time clock instead of polling each other,
// which keeps sound and picture in sync without any cross-object state.
enum FlyByMotion {
    // Fraction of the crossing spent fading in/out at each end.
    static let fadeFraction: Double = 0.06

    /// Eased progress 0...1 across the full crossing (easeInOutSine).
    static func progress(elapsed: TimeInterval, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 1 }
        let t = min(max(elapsed / duration, 0), 1)
        return -(cos(.pi * t) - 1) / 2
    }

    /// Plane's normalized x position: 0 = just off the left edge, 1 = just off the right edge.
    static func normalizedX(elapsed: TimeInterval, duration: TimeInterval) -> Double {
        progress(elapsed: elapsed, duration: duration)
    }

    /// Fade envelope: ramps in over the first `fadeFraction`, holds, ramps out over the last.
    static func opacity(elapsed: TimeInterval, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 1 }
        let t = min(max(elapsed / duration, 0), 1)
        if t < fadeFraction { return t / fadeFraction }
        if t > 1 - fadeFraction { return (1 - t) / fadeFraction }
        return 1
    }

    /// Gentle vertical bob in normalized units (-1...1); the view scales this by point size.
    static func bob(elapsed: TimeInterval) -> Double {
        sin(elapsed * 1.6)
    }
}
