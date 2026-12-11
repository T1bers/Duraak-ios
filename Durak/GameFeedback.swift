#if canImport(UIKit) && canImport(AVFoundation)
import AVFoundation
import UIKit

/// Plays the original effects cut from the user's reference gameplay video.
@MainActor
enum GameFeedback {
    private static var players: [AVAudioPlayer] = []
    private static var sessionActive = false

    static func beginSession() {
        sessionActive = true
    }

    static func endSession() {
        sessionActive = false
        players.forEach { $0.stop() }
        players.removeAll()
    }
    private static let cardMoveAudio = "//FcQAOf/N4CAExhdmM2MS4xOS4xMDEAAjBADv/xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARhAB//xXEBYv/wA2JpsCnt/X9fxC1LZ9vhePt15nPHrv/s+/2Pv9j7v1ePPPj7jW/1QN/0ngAEGD6oz8FcjdSO49JXYMWSke/6nyEAhncjaeTJ6bPE8fcJyyY/SQjZAhnsQRecnUyBNaZXBggiBTEDJIPWTBlieuzJKQ4hVsELdAg0BAjSESHjwBBtMhdnWiS3I+ASSdC8SfEIV4BOJcJQ4xC5A5rIBfYjSYUyuUgFBBKSBwL5eDXpIQZQD+GhJMUEe6SIm0TpUCcQ1SmPqjwTnrmY5GRVI18Gt6HugpB8ciMhEYFUchMmEJEPmmpQ0bAiDB7AQvFVrMplJxpZOPFodeCxCN3Jkc9pSOY0D5vfCJlAk3RqjnuzVf8iQVEmwkKWJPsmJJNrSboROLDJQ4hKGy0xkUIvZwP2bib0UGCtAkEJIKSQOEi2ERiwyL0kTB8V/mWGFItn3XQEgm6oTxGOJ5HKE8beJ0Gkq+GJYCuShw6GMRWwjIoc/a93/2o52uohkIEwhPoEJcGsC/wyZzk0HIz5pGMf7ztTBgEhju4MPyifSp55ZraOmrOPoXF8daLyefITpRHnSgQMEkpBGFFyeDQhI7MCF3kTLQJFI5CQG8R6rtwBNMHVtZxMVnwNAKqMMV8+mLYRGYWf2S1gLmqIkzj+l0iTbLrFHFmtCLHTqSPZSL9y2aQbEJSouBTiN8ZJtSo5hI1YnAxFah+n4GIk0JDAZizKZGNfJ4VJHTachShkYeAI4yWQySyds0zjIyUE5PUCUOASVhagy5OPHIzcOSvaklwjQk9XGI4PIEcxlqkjYBBlbDzLIqM3BCMmr2SQhyrpZgMKXZn8brlVJRF3Wef0EVDtImQgy8mKVKG5CG8hEsPLJavYVDoyY5mV87Xd8iIxHEySUqSSpSiWS1ErXbpPXMMlalEz3CMgknxsqE9dqaXHnG/D/8VxAG9/8APj1E+dgoNusVL6zvJPPz8cfmazjfr715+3VV671qOu/qwyNBQUFBQUFBYgoKCgoKCgqn81BQX4q766FBQUFBTTgoL+qshQUFfOgoKCtl+a/8UFBQVmI6NBfmoKCgoKC/FWXGgoKCgtgV/yv+V/ytFBTjYQUFBda/8X/igoKCgqnFfzX/K+NBQUtwX/i/qrIUFBQUFNON1r/xfiqndxTTu7hQV/yv+V4TIT4YSODIDu7gT14AoKCgoKCgpp3d9df8r/laKOwgoK4Kad2XFNWBQUFBR14jvD/8VxAAf/8AKAwg+EQgA7/8VxAAX/8ARggB//xXEAGv/wAzDEB6CB9hELn//v//aGvNL1H5yICH6jQYe3NabVwMN0JqUpNhsqLwEFTkJhw//FcQC6f/ADcNQBQm0QRCMOywNhEJrnr3++J5NXkrxXWUyeav69vPr355m65gOYSIH7WMY9ZPoU6FOQnBtG8bZRRQCn8ImPTs88OtEH0rZv4upI5K2wjapkolG6U3UD/TsbMHc/jsx9pSiHyTcdCTSZKeLY2+JVyLG6otMlEn5zqMT9JqklvLLKqzj3wkjPv7O/syW2l2kYCsinu18r7VmiLesHv7lvYmF2BmPaPdWeZ8Bv/M3wvwWYeKrNGSITBRykCdwkDxyc4pG0AlUaRkoJRxY9jVO4gmUTm3CGPpUHpyOolksxaIsQSOsiOBKTiYgSqI5+u/U3UHIKJ2VlcX6Sj7Y3drWnkbdjCy84Zv3ZtLZNlLFnkW8TDZSbrY8qzINOmlRapEMBZIhIoJoNsFkQyrHUafga+sLgTQk71OY+YKUKnAKDNhSBLRVRJQKLFk9SNXfbZPUjEBks9U1U2FJAAA9F8hzdAPP1NDmEUWVP7x5c3//FcQAH//ACgMIPhEIAO"
    private static let dealAudio = " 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";
    private static let trumpAudio = "//FcQAOf/N4CAExhdmM2MS4xOS4xMDEAAjBADv/xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARggB//xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARggB//xXEALv/wA4lKIIBQIbQNiEIBETj+f3/9v/7vjBcHh4esQYdrda2WkaGhYEHTpydCYTjPJoF/HJhOTgSidS+TxOSJ5nPk9HpCejz5PMY8ngqhOGEbf6AU/pmBUHP/xXEA/n/wA1puZUFOgb+v6/nf44z1Kz7fr47fh58dd/p/2A+/2fev9u/tn6/o/UC3+iQeAFPofcBI6BDY913M/wPrKuPX+IZBZt6l8KyMkrcBBKCEe+QqGJ1MvY5sMIPWQiSbEB4Drfvz8buO73T+Em98pSCFmdOssnUeQLNIZ6jxmQQyo5hN8cnIg2cAgdhB8Eg45CE8iYJOjgCeAtE6MKfkZ0GQdJISU1Ggmxdjn/KaF7ctYvGl2IoIBCCSbOPb6reM880kyB0cQnT6nmzxzdSM9Y9HdSkZvVH0smFNizUJ/cW0CVKWRkR4mXzHBreVmN+SC4cxx1lyOiJAEmMIlhr2NhuUmNVoQJchk5EMlHtkHYsnP0ZDgmHIwoBGGu0XVwHpzknl/9ISqCIz3VFBJyzYnR24jeieJewb/z1qAjRYSjzMFi4AzH0AiI7OaNAqywk3vlB0qtJqHlRWQQELU4lnqRG1oCBMmTyCCOFqycNud/Zty456DJkwUmg5T9Ym3U3dBJdYnASRqHJQYd1jwFhIibTNJTKRkdUK7GiukWPKHDMrWf4MaN3iolAnZ0nSiTdsmjfNDAoBZCFfl5hNa8qVycGZWufJGUSmY2trBJ+RJ5DTE5sggWYTqvIuASJiyU6bJkbDyM6rUZaFN2GQWfIa/9fVWU60Ft/j/8VxAKB/8AQCbNvylfxqiRBibLFEBAiwhkI3HPA71ev+v2Yn49+T9X2fj8/v/5//Hc8VX/u7/+3A43+BiigQHU5U4xJyRDIQOf/BpIxlJ1UpOqYhqqrIHWyxS/NDVhK2jVMWgKJNDYL57AOL8rEWcu43oCsQaGdnoeISI41e3Db/q7kjg7czBD+bTizIBHr/OfB2TIsNqW1KmdSqpH1guheL90smOjRLI1dRqjf/x/i9U1ED5ruLL5EJaFD+CJRiEhL5KukcsAJDJwf420g+ZkVRiMZntO1CRWknKs4VlXN2USggrUBE8EjKlEXgxWYMrDJDCSCL2b8r8wSQmsXr6rQ8Vy7JthShM/NrJYJYxyMFxKGKtxkzCIRIJEMfZfqLvtAd0mzii3Ihu2hdLBiNpeRtZQHxN0Xtd8qiL+9/Gzv/xXEABn/wBGIG0cA=="
    private static var soundEnabled: Bool { UserDefaults.standard.object(forKey: "durak.sound.enabled") as? Bool ?? true }
    private static var hapticsEnabled: Bool { UserDefaults.standard.object(forKey: "durak.haptics.enabled") as? Bool ?? true }

    static func playDeal() {
        guard sessionActive, soundEnabled else { return }
        playOriginal(dealAudio)
    }

    static func playPickup() {
        guard sessionActive else { return }
        playTurnHaptic()
        guard soundEnabled else { return }
        // This is the original card-collection sound from the "Беру" action.
        playOriginal(cardMoveAudio)
    }

    static func playTurnHaptic() {
        guard sessionActive, hapticsEnabled, UIDevice.current.userInterfaceIdiom == .phone else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.72)
    }

    static func playCard(isTrump: Bool) {
        guard sessionActive else { return }
        playTurnHaptic()
        guard soundEnabled else { return }
        playOriginal(isTrump ? trumpAudio : cardMoveAudio)
    }

    static func playFanfare(won: Bool) {
        guard sessionActive, hapticsEnabled, UIDevice.current.userInterfaceIdiom == .phone else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(won ? .success : .error)
    }

    private static func playOriginal(_ encoded: String) {
        guard sessionActive, soundEnabled,
              let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters),
              let player = try? AVAudioPlayer(data: data) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        player.volume = 0.85
        players.removeAll { !$0.isPlaying }
        players.append(player)
        player.play()
    }
}
#else
/// No-op implementation used by the cross-platform Swift package test target.
enum GameFeedback {
    static func beginSession() {}
    static func endSession() {}
    static func playDeal() {}
    static func playPickup() {}
    static func playTurnHaptic() {}
    static func playCard(isTrump: Bool) {}
    static func playFanfare(won: Bool) {}
}
#endif
