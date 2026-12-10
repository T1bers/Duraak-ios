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
        play(noiseSwipe())
        if isTrump {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                play(chord([523.25, 659.25, 783.99], duration: 0.22))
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
        play(melody(notes, duration: 0.19))
    }

    private static func play(_ samples: [Float]) {
        guard soundEnabled, let data = makeWAV(samples), let player = try? AVAudioPlayer(data: data) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        player.volume = 0.72
        players.removeAll { !$0.isPlaying }
        players.append(player)
        player.play()
    }

    private static func noiseSwipe() -> [Float] {
        let rate = 22050.0
        return (0..<Int(rate * 0.16)).map { i in
            let t = Double(i) / rate
            let envelope = pow(max(0, 1 - t / 0.16), 2.2)
            return Float(Double.random(in: -1...1) * envelope * (0.65 + 0.35 * sin(2 * .pi * 27 * t)) * 0.28)
        }
    }

    private static func chord(_ frequencies: [Double], duration: Double) -> [Float] {
        let rate = 22050.0
        return (0..<Int(rate * duration)).map { i in
            let t = Double(i) / rate
            let envelope = min(1, t * 18) * max(0, 1 - t / duration)
            let value = frequencies.reduce(0.0) { $0 + sin(2 * .pi * $1 * t) } / Double(frequencies.count)
            return Float(value * envelope * 0.24)
        }
    }

    private static func melody(_ frequencies: [Double], duration: Double) -> [Float] {
        let rate = 22050.0
        var output: [Float] = []
        for frequency in frequencies {
            for i in 0..<Int(rate * duration) {
                let t = Double(i) / rate
                let envelope = min(1, t * 20) * max(0, 1 - t / duration)
                let wave = sin(2 * .pi * frequency * t) + 0.22 * sin(2 * .pi * frequency * 2 * t)
                output.append(Float(wave * envelope * 0.25))
            }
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
