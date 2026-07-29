import AVFoundation

// Plays the bundled jet flyby clip during the fly-by overlay, matching its
// rate to the crossing duration and panning it left-to-right in step with
// the plane so the sound arrives from the same place the eye is looking.
final class FlyBySound {
    static let shared = FlyBySound()
    private init() {}

    private var player: AVAudioPlayer?
    private var panTimer: Timer?

    // Runtime of the source clip, used to compute the playback rate needed
    // to stretch/compress it to match a given crossing duration.
    private static let clipDuration: TimeInterval = 5.976

    /// Creates a throwaway player, prepares it, and briefly plays it at
    /// zero volume. The first `AVAudioPlayer` playback in a process pays a
    /// real one-time cost — measured as a ~500-700ms stall on the fly-by's
    /// first frame. `prepareToPlay()` alone (buffering/decoding) wasn't
    /// enough to absorb it; actually starting playback once, silently, is
    /// what's needed to engage the audio hardware output route ahead of time.
    func warmUp() {
        guard let url = Bundle.main.url(forResource: "airplane", withExtension: "mp3"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.volume = 0
        p.prepareToPlay()
        p.play()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            p.stop()
        }
    }

    /// Starts playback timed to a crossing of `duration` seconds, with `planeX`
    /// called every tick to read the plane's current normalized x (0...1) for panning.
    func play(duration: TimeInterval, planeX: @escaping () -> Double) {
        stop()
        guard Config.flyBySoundEnabled,
              let url = Bundle.main.url(forResource: "airplane", withExtension: "mp3") else { return }

        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.enableRate = true
        let rate = Float(Self.clipDuration / max(duration, 0.1))
        p.rate = min(max(rate, 0.5), 2.0)
        p.pan = -1
        p.volume = 0.85
        p.prepareToPlay()
        player = p
        p.play()

        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self, let player = self.player, player.isPlaying else {
                self?.stop()
                return
            }
            let x = planeX()
            player.pan = Float(min(max(x * 2 - 1, -1), 1))
        }
        RunLoop.main.add(timer, forMode: .common)
        panTimer = timer
    }

    func stop() {
        panTimer?.invalidate()
        panTimer = nil
        player?.stop()
        player = nil
    }
}
