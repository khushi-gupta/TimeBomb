import AVFoundation
import UIKit

/// Sound and vibration. Sounds are synthesised, off by default, and respect the silent switch.
@MainActor
enum Feedback {
    static var soundOn: Bool { UserDefaults.standard.bool(forKey: "sound") }

    static func beat(_ stage: Stage, intensity: Intensity) {
        guard intensity != .calm, stage > .lit else { return }
        switch stage {
        case .critical:
            tone(75, 0.16, 0.8, .sine); tone(62, 0.2, 0.7, .sine, after: 0.2)
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            Task { try? await Task.sleep(for: .milliseconds(180)); UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        case .hot:
            tone(1500, 0.03, 0.16, .square)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        default:
            tone(1500, 0.03, 0.07, .square)
        }
    }
    static func snip() {
        tone(2600, 0.05, 0.3, .square); tone(1300, 0.06, 0.3, .square, after: 0.07)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func armed() {
        tone(300, 0.25, 0.4, .square)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    }
    static func defused() {
        for (i, f) in [880.0, 1108, 1318].enumerated() { tone(f, 0.3, 0.15, .sine, after: Double(i) * 0.12) }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func detonated() {
        tone(110, 1.2, 0.8, .square)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    // MARK: Tone generator

    enum Wave { case sine, square }
    private static let engine = AVAudioEngine()
    private static var players: [AVAudioPlayerNode] = []
    private static var nextPlayer = 0
    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    static func tone(_ hz: Double, _ length: Double, _ volume: Double, _ wave: Wave, after delay: Double = 0) {
        guard soundOn else { return }
        let rate = format.sampleRate
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount((delay + length) * rate)) else { return }
        buffer.frameLength = buffer.frameCapacity
        let out = buffer.floatChannelData![0], lead = Int(delay * rate)
        var phase = 0.0
        for n in 0..<Int(buffer.frameLength) {
            guard n >= lead else { out[n] = 0; continue }
            let t = Double(n - lead) / rate, p = t / length
            phase += 2 * .pi * hz * pow(0.5, p) / rate
            let s = wave == .sine ? sin(phase) : (sin(phase) >= 0 ? 0.6 : -0.6)
            out[n] = Float(s * volume * exp(-5 * p) * min(1, t / 0.002))
        }
        do {
            if players.isEmpty {
                for _ in 0..<4 {
                    let p = AVAudioPlayerNode()
                    engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format); players.append(p)
                }
            }
            if !engine.isRunning {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
                try AVAudioSession.sharedInstance().setActive(true)
                try engine.start()
            }
        } catch { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }
}
