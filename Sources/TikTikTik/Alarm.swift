import AppKit
import AVFoundation

/// Loops the bundled "Soft Landing" bells until stopped.
@MainActor
final class Alarm {
    private var player: AVAudioPlayer?

    func start() {
        guard player == nil else { return }
        guard let url = Bundle.main.url(forResource: "soft-landing", withExtension: "wav"),
              let p = try? AVAudioPlayer(contentsOf: url) else {
            NSSound.beep()
            return
        }
        p.numberOfLoops = -1
        p.play()
        player = p
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
