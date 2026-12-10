#if canImport(UIKit) && canImport(AVFoundation)
import AVFoundation
import UIKit

/// Plays the original effects cut from the user's reference gameplay video.
@MainActor
enum GameFeedback {
    private static var players: [AVAudioPlayer] = []
    private static let cardMoveAudio = "//FcQAOf/N4CAExhdmM2MS4xOS4xMDEAAjBADv/xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARhAB//xXEBYv/wA2JpsCnt/X9fxC1LZ9vhePt15nPHrv/s+/2Pv9j7v1ePPPj7jW/1QN/0ngAEGD6oz8FcjdSO49JXYMWSke/6nyEAhncjaeTJ6bPE8fcJyyY/SQjZAhnsQRecnUyBNaZXBggiBTEDJIPWTBlieuzJKQ4hVsELdAg0BAjSESHjwBBtMhdnWiS3I+ASSdC8SfEIV4BOJcJQ4xC5A5rIBfYjSYUyuUgFBBKSBwL5eDXpIQZQD+GhJMUEe6SIm0TpUCcQ1SmPqjwTnrmY5GRVI18Gt6HugpB8ciMhEYFUchMmEJEPmmpQ0bAiDB7AQvFVrMplJxpZOPFodeCxCN3Jkc9pSOY0D5vfCJlAk3RqjnuzVf8iQVEmwkKWJPsmJJNrSboROLDJQ4hKGy0xkUIvZwP2bib0UGCtAkEJIKSQOEi2ERiwyL0kTB8V/mWGFItn3XQEgm6oTxGOJ5HKE8beJ0Gkq+GJYCuShw6GMRWwjIoc/a93/2o52uohkIEwhPoEJcGsC/wyZzk0HIz5pGMf7ztTBgEhju4MPyifSp55ZraOmrOPoXF8daLyefITpRHnSgQMEkpBGFFyeDQhI7MCF3kTLQJFI5CQG8R6rtwBNMHVtZxMVnwNAKqMMV8+mLYRGYWf2S1gLmqIkzj+l0iTbLrFHFmtCLHTqSPZSL9y2aQbEJSouBTiN8ZJtSo5hI1YnAxFah+n4GIk0JDAZizKZGNfJ4VJHTachShkYeAI4yWQySyds0zjIyUE5PUCUOASVhagy5OPHIzcOSvaklwjQk9XGI4PIEcxlqkjYBBlbDzLIqM3BCMmr2SQhyrpZgMKXZn8brlVJRF3Wef0EVDtImQgy8mKVKG5CG8hEsPLJavYVDoyY5mV87Xd8iIxHEySUqSSpSiWS1ErXbpPXMMlalEz3CMgknxsqE9dqaXHnG/D/8VxAG9/8APj1E+dgoNusVL6zvJPPz8cfmazjfr715+3VV671qOu/qwyNBQUFBQUFBYgoKCgoKCgqn81BQX4q766FBQUFBTTgoL+qshQUFfOgoKCtl+a/8UFBQVmI6NBfmoKCgoKC/FWXGgoKCgtgV/yv+V/ytFBTjYQUFBda/8X/igoKCgqnFfzX/K+NBQUtwX/i/qrIUFBQUFNON1r/xfiqndxTTu7hQV/yv+V4TIT4YSODIDu7gT14AoKCgoKCgpp3d9df8r/laKOwgoK4Kad2XFNWBQUFBR14jvD/8VxAAf/8AKAwg+EQgA7/8VxAAX/8ARggB//xXEAGv/wAzDEB6CB9hELn//v//aGvNL1H5yICH6jQYe3NabVwMN0JqUpNhsqLwEFTkJhw//FcQC6f/ADcNQBQm0QRCMOywNhEJrnr3++J5NXkrxXWUyeav69vPr355m65gOYSIH7WMY9ZPoU6FOQnBtG8bZRRQCn8ImPTs88OtEH0rZv4upI5K2wjapkolG6U3UD/TsbMHc/jsx9pSiHyTcdCTSZKeLY2+JVyLG6otMlEn5zqMT9JqklvLLKqzj3wkjPv7O/syW2l2kYCsinu18r7VmiLesHv7lvYmF2BmPaPdWeZ8Bv/M3wvwWYeKrNGSITBRykCdwkDxyc4pG0AlUaRkoJRxY9jVO4gmUTm3CGPpUHpyOolksxaIsQSOsiOBKTiYgSqI5+u/U3UHIKJ2VlcX6Sj7Y3drWnkbdjCy84Zv3ZtLZNlLFnkW8TDZSbrY8qzINOmlRapEMBZIhIoJoNsFkQyrHUafga+sLgTQk71OY+YKUKnAKDNhSBLRVRJQKLFk9SNXfbZPUjEBks9U1U2FJAAA9F8hzdAPP1NDmEUWVP7x5c3//FcQAH//ACgMIPhEIAO"
    private static let trumpAudio = "//FcQAOf/N4CAExhdmM2MS4xOS4xMDEAAjBADv/xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARggB//xXEABf/wBGCAH//FcQAF//AEYIAf/8VxAAX/8ARggB//xXEALv/wA4lKIIBQIbQNiEIBETj+f3/9v/7vjBcHh4esQYdrda2WkaGhYEHTpydCYTjPJoF/HJhOTgSidS+TxOSJ5nPk9HpCejz5PMY8ngqhOGEbf6AU/pmBUHP/xXEA/n/wA1puZUFOgb+v6/nf44z1Kz7fr47fh58dd/p/2A+/2fev9u/tn6/o/UC3+iQeAFPofcBI6BDY913M/wPrKuPX+IZBZt6l8KyMkrcBBKCEe+QqGJ1MvY5sMIPWQiSbEB4Drfvz8buO73T+Em98pSCFmdOssnUeQLNIZ6jxmQQyo5hN8cnIg2cAgdhB8Eg45CE8iYJOjgCeAtE6MKfkZ0GQdJISU1Ggmxdjn/KaF7ctYvGl2IoIBCCSbOPb6reM880kyB0cQnT6nmzxzdSM9Y9HdSkZvVH0smFNizUJ/cW0CVKWRkR4mXzHBreVmN+SC4cxx1lyOiJAEmMIlhr2NhuUmNVoQJchk5EMlHtkHYsnP0ZDgmHIwoBGGu0XVwHpzknl/9ISqCIz3VFBJyzYnR24jeieJewb/z1qAjRYSjzMFi4AzH0AiI7OaNAqywk3vlB0qtJqHlRWQQELU4lnqRG1oCBMmTyCCOFqycNud/Zty456DJkwUmg5T9Ym3U3dBJdYnASRqHJQYd1jwFhIibTNJTKRkdUK7GiukWPKHDMrWf4MaN3iolAnZ0nSiTdsmjfNDAoBZCFfl5hNa8qVycGZWufJGUSmY2trBJ+RJ5DTE5sggWYTqvIuASJiyU6bJkbDyM6rUZaFN2GQWfIa/9fVWU60Ft/j/8VxAKB/8AQCbNvylfxqiRBibLFEBAiwhkI3HPA71ev+v2Yn49+T9X2fj8/v/5//Hc8VX/u7/+3A43+BiigQHU5U4xJyRDIQOf/BpIxlJ1UpOqYhqqrIHWyxS/NDVhK2jVMWgKJNDYL57AOL8rEWcu43oCsQaGdnoeISI41e3Db/q7kjg7czBD+bTizIBHr/OfB2TIsNqW1KmdSqpH1guheL90smOjRLI1dRqjf/x/i9U1ED5ruLL5EJaFD+CJRiEhL5KukcsAJDJwf420g+ZkVRiMZntO1CRWknKs4VlXN2USggrUBE8EjKlEXgxWYMrDJDCSCL2b8r8wSQmsXr6rQ8Vy7JthShM/NrJYJYxyMFxKGKtxkzCIRIJEMfZfqLvtAd0mzii3Ihu2hdLBiNpeRtZQHxN0Xtd8qiL+9/Gzv/xXEABn/wBGIG0cA=="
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
        playOriginal(isTrump ? trumpAudio : cardMoveAudio)
    }

    static func playFanfare(won: Bool) {
        guard hapticsEnabled, UIDevice.current.userInterfaceIdiom == .phone else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(won ? .success : .error)
    }

    private static func playOriginal(_ encoded: String) {
        guard soundEnabled,
              let data = Data(base64Encoded: encoded),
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
    static func playTurnHaptic() {}
    static func playCard(isTrump: Bool) {}
    static func playFanfare(won: Bool) {}
}
#endif
