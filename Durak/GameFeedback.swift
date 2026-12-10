#if canImport(UIKit) && canImport(AVFoundation)
import AVFoundation
import UIKit

/// Synthesized game sound effects and native iPhone haptics.
@MainActor
enum GameFeedback {
    private static var players: [AVAudioPlayer] = []
    private static var soundEnabled: Bool { UserDefaults.standard.object(forKey: "durak.sound.enabled") as? Bool ?? true }
    private static var hapticsEnabled: Bool { UserDefaults.standard.object(forKey: "durak.haptics.enabled") as? Bool ?? true }

    static func playTurnHaptic() {
        guard hapticsEnabled, UIDevice.current.userInterfaceIdiom == .phone else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.72)
    }

    static func playCard(isTrump: Bool) {
        playTurnHaptic()
        guard soundEnabled else { return }
        play(cardFlick())
        if isTrump {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.035) {
                play(trumpChime())
            }
        }
    }

    static func playFanfare(won: Bool) {
        if hapticsEnabled, UIDevice.current.userInterfaceIdiom == .phone {
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(won ? .success : .error)
        }
        guard soundEnabled else { return }
        let notes = won ? [523.25, 659.25, 783.99, 1046.5] : [392.0, 349.23, 293.66, 220.0]
        play(melody(notes, duration: 0.22))
    }

    private static func play(_ samples: [Float]) {
        guard soundEnabled, let data = makeWAV(samples), let player = try? AVAudioPlayer(data: data) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        player.volume = 0.72
        players.removeAll { !$0.isPlaying }
        players.append(player)
        player.play()
    }

    /// Layered, short paper/card flick: a soft low tap followed by a bright textured scrape.
    private static func cardFlick() -> [Float] {
        let rate = 22050.0
        let count = Int(rate * 0.23)
        let raw = (0..<count).map { _ in Double.random(in: -1...1) }
        var smoothed = raw
        for i in 1..<count { smoothed[i] = smoothed[i - 1] * 0.58 + raw[i] * 0.42 }
        var output = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / rate
            let attack = min(1, t / 0.008)
            let decay = exp(-t * 15.5)
            let flutter = 0.72 + 0.28 * sin(2 * .pi * 31 * t)
            let bright = (raw[i] - smoothed[i]) * 0.68
            let paper = smoothed[i] * 0.32
            let tap = exp(-pow((t - 0.012) / 0.009, 2)) * 0.24
            output[i] = Float((bright + paper) * attack * decay * flutter * 0.22 + tap * decay)
        }
        return output
    }

    /// A short, bright metallic chime reserved for trump cards.
    private static func trumpChime() -> [Float] {
        let rate = 22050.0
        let notes: [(Double, Double)] = [(659.25, 0.00), (830.61, 0.075), (987.77, 0.15)]
        let count = Int(rate * 0.52)
        return (0..<count).map { i in
            let t = Double(i) / rate
            var value = 0.0
            for (frequency, delay) in notes where t >= delay {
                let local = t - delay
                let envelope = min(1, local * 90) * exp(-local * 7.2)
                let fundamental = sin(2 * .pi * frequency * local)
                let partial = 0.32 * sin(2 * .pi * frequency * 2.76 * local)
                value += (fundamental + partial) * envelope
            }
            return Float(value * 0.105)
        }
    }

    private static func melody(_ frequencies: [Double], duration: Double) -> [Float] {
        let rate = 22050.0
        let gap = 0.025
        var output: [Float] = []
        for (index, frequency) in frequencies.enumerated() {
            for i in 0..<Int(rate * duration) {
                let t = Double(i) / rate
                let envelope = min(1, t * 24) * exp(-t * 4.1)
                let vibrato = 1 + 0.0025 * sin(2 * .pi * 5.2 * t)
                let fundamental = sin(2 * .pi * frequency * vibrato * t)
                let second = 0.24 * sin(2 * .pi * frequency * 2 * t)
                let third = 0.08 * sin(2 * .pi * frequency * 3 * t)
                let accent = index == frequencies.count - 1 ? 1.18 : 1.0
                output.append(Float((fundamental + second + third) * envelope * 0.19 * accent))
            }
            output.append(contentsOf: repeatElement(Float(0), count: Int(rate * gap)))
        }
        return output
    }

    private static func makeWAV(_ samples: [Float]) -> Data? {
        guard !samples.isEmpty else { return nil }
        let rate: UInt32 = 22050
        let bytes = UInt32(samples.count * 2)
        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        appendLE(bytes + 36, to: &data)
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        appendLE(UInt32(16), to: &data)
        appendLE(UInt16(1), to: &data)
        appendLE(UInt16(1), to: &data)
        appendLE(rate, to: &data)
        appendLE(rate * 2, to: &data)
        appendLE(UInt16(2), to: &data)
        appendLE(UInt16(16), to: &data)
        data.append(contentsOf: Array("data".utf8))
        appendLE(bytes, to: &data)
        for sample in samples {
            let clipped = max(-1, min(1, sample))
            appendLE(UInt16(bitPattern: Int16(clipped * Float(Int16.max))), to: &data)
        }
        return data
    }

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
    }
}
#else
/// No-op implementation used by the cross-platform Swift package test target.
enum GameFeedback {
    static func playTurnHaptic() {}
    static func playCard(isTrump: Bool) {}
    static func playFanfare(won: Bool) {}
}
#endif
