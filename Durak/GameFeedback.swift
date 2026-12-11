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
    private static let dealAudio = "//FcQAOf/N4CAExhdmM2MS4xOS4xMDEAAjCADv/xXEBcX/wA9p5sPzf5v83+V3L74/S+Hemv0tx617pe9Zd65+OceDW0sPF+GfuNL///6OdB/4cX53TyVgAObK1L2vyx3J+r7aIAH8LWYcEBnCOfvd0D/A1OXOg5NB9+6A/XyYDvX9fMWdAdIzOD7hyPt77JmX7Prr+x2LZ4NrfZLZJkL80QIPjX+3SWfO6P+9ZgzLWZIw+8YdZw75ayARViMiEEzD4snEzA+7VKHTrHBpHQ+TU0CHKwZvd/bGCj+bvPVzr7i9e41kw25/I5NDJgYpWAyAR4IGfR63IGNYw4PALQo/ZJ/DkrO4uFNZoLSCu/54IWROI/vdsqUflnwHUvTX1Lq+ruN8xcm/Fy6GCSB9QzXhOhpIlEPVub/kdy05w67AxzYNdEyzeMzEt0FQAjvWs3Rn5/zDJw5dBQ0HBAV2TQ0Ssrr2TB33xDO4usutPKae2BnyfDUKL3bpLNPUkRyCSNe7fxcjfINi8/IXrTcAvTuTBSeldoXYKxQ+Z5/tiswyoDquZwWmG0F6q/Ee9zXuWr5Gpg5rmytpXUeVAY5WquiuqY38R63rqB/5900i4L6svnPTcpkzoCeNNNwgEHQeUuK8PogOf6zJmn567EVMWuxR5q+GTujpO3RVKHj+XgfD9maHrEdtYr7J4z/SuptTj+fqcuQU/RXe2QfpnjOQYN3RJ/XldRMqSQl/1a6D3rWBfJ6lXUwfS5mJgpSI1ccORZA7DmUIsYzoSCfo9/czYIKc6yzsLUem/kOkOR+/N/YSTKazQcwbS4vscTq/8fF8ADTfi+X7msn4ifgVsSWgbMlgWzbeXXRunJ7xO6w9x2HOOdJts8FZAbPWEx3jodFT34aI+O8b6v2MQAmY99SmOTAWgB1fD5yoQlrmtv8J4D0/x/QxeTMqg8B/o6+cd0Co7IQv3Lqy3nvRTsixzqjr+XubJeF89PwUOUmvjXN9Nh+4kX7tWac6F5Jj3uDiU14P/xXEAvf/wBGPeb64CxG/Xji+44541X56sj1o77lZJd1l3VsRXQC5cd+s2578ug6eFg6+p7K5+RWPvjr6+B7iOQN94DZw37GkefiMJ0W+xTfcy2yDPX2Dp8iwWSxwv2s/fE6z1XWb9EUq1V9Wvnf2yDRJI6VXtpOTF1ivfJYRbbswoJys8N1Dn3U1rETYDaVdMUZYtJqEyxm1mXd42vLnE6eTI6H0czpIhKZIifELSh1Fe+bRl21FVMGvtqYZYzaGykp0LEWRaNunjNQwrdqrcbvCzHuCEK+oxiS6V5k7lgp77MGnr03+Gu++3lIhseqJJb5JMyaRRC/yjfNowG+hbEVPKFOqdKdGgqwzKSJK2kIJZmXSMDT8pYB6vCMQSIl4BilIRGFltIKESESsZNS0XTsOpZsab1yCkLIbIqHJ4QmvjR2WYUkwyLXOgM+avEbGlB9tnQsarbRaeTpJfzJGQGmQ0IAExJgkWy6eBEziOqalVVyOFNSiIgz4D/8VxAHJ/8AT43gCjCeYSKhiKYjrx66mu5Oqw78+OKrO48S96Oto1mOOb0LQeMittsPKyKm57gVNmDxcqWKe+TIzrtpIuvrnTUEL9YXUyn72z/AWMnekCHbAdi6/bpNGEqSIVZ3Hz8Bo0rZz5eb1OX36UGFU9Cpuwzfhsoz02wPB3zkNvUP4lPf1IJU9GDKSk60st4wreiF9zotDozVnwpe3VPapIiaiW9q1g7FSlApcXBOB/yMQA70MiqHUxcyvBmxm8HhGGplnXkjROXzPw9hxOD3MGnNKwv2FuvtbFS24YbUHD/8VxAG//8ATA3gClTIRUCRkCSHPrj34nXNaqWy3Oa5571dTnPNZeZ5UyXudC0tgHqyuhFfAXWpQ0FYmoRGgkySe1NEMvMI7MJwzmmaHsW2oUfFSXh1YuuArEliA+sZ+xkhRXMg/fuolh8X3r3ipYuqr17WTpFCgJui4YdAeYhIn/WA7u6pPaFnh+VOvvstSfIK0fSGsME/ruaIQeg+YCO0828BGWygZGECZxnn4H/CUoAY5MLC9XQLVx2tdsvq3Sc4SAYNvJfVHHg7TQVJEe1ARzHvClNHRlnBzzqOlI4//FcQBvf/AEgN4sqEoKIhvz659ud+0zL1zz1tx3nFesuScytYtV1dVe9WGmesZ/Knz5ovqtznz4cULT8sB/ZHoajnRs6bTYdQel+U3O5ELCcj3B9QSl1lRAXRVhbTD62JChL81DoMBrdYdoEgHmwhzxMU4m4ikSi5MbgcWlEz0oV66nOaLBcHt/biysMA48hHmksP1GO5bPjYjOLNjaEHD8ztmLBJmoKmtOdTcXkWFqTozUr1dq1GdtzQU6qkWAYA4XC9ZOdTMTywZx+1A1vixyYGtNGfuvwMtazqJI4//FcQBnf/AEuN4Al9YkfpXNTjL4cd7a3O2qvvd3KpUppUtinQ/2HTHgwxK5pa6o2QDrqsqqG7cCURCZC3qPdTAmm3+MrmLXG1HW4OpsMSHfngSBKfx/fzaBl27V2qoUN+oTwQz6HYGeXtLL0aQAPNqJJWcFPMTlhkW5rUNArAJAHOnDHSF+si0TTokQbsY4phBkJwFcwmPd7ZjMQhMNqot4zIV2ALVYkUsw/Os2N9dFqaUaRvOMrfKv6+29I8nST3XdKKDE9/eCCU5TfCHD/8VxAGh/8ATw3gCX3qznxvzrr117eKzXOu7Uyt6qhUq5e4TFg6caTltjmV2Bn46VxIRb/ETMu5l3EbZdp9iz3OLN3d4k437+kxn3BZHJYAFSM+WU56/sKganM2iUwucakL+kbzB5cQtn7OyxQWhC6A1VGjwIKXBygBpYwdpKQwO36IGzgeA9gFMB9/gXYRC1VsPWkAJ/IYrvMYHR1hQuLAPJIKVclBKxD53Fl28OgZTM3q37VpVuH+SwBc6+xF3WpgQZfOs5vN4AJrCjQAMRw//FcQBs//AEqV4uIEpPtv29ep55886rmcc6zm9VzSZM1uKukKipY3ySd0nmrN0WS9Cj9i1n8mqnY2QeyhfA7mHdop+YnYZLzAOZk85kPCLccoJ7vuwBdFCaIfEdsgWY7YpMbYdlmvqEiw1j9HRHZskZYltaGHslsso7vyw+KjkzN0hQug2l+GJudpugTMFzYmhZxGfXOt3QZGgudEA7tSFJsSDQb4ol+BzIzxQxGFbRvVdAZRe3vWKCi6UMACjsDz7ypy3gHMj4CEW5DoSBN2CDpQBlvtBiA4P/xXEAqH/wBOJ+NinLa/zfem3pD8uaSEuVZ/tzrn23z52yWeaXv7a+O4+prAJreBCR/FLIqorgjL5rlua65FoqEhhkldejcahUCtOx82pOQKWi67aYY2m/t9fLIbHziqUeUgTud9TJkY5XZ49beZd2bLZC0+qhPaVlG358t4lK9d04zVSBXfSFoGzSS/Y+2aWUXFBm49jBFVYoBVMV8iL3bU5dF54kGZxQ37l3CSCGWBaR9P6b7Ry/9uqVHjMvF4yysCMJTDlQGDk3DFeS/ieyLNZQA7QA3706gIDAg859mm3fnt1aJu4V3Rtn9C68qnrSGSeP7xH+VRyoSxz1i3I3xt7LPtvKOktL/M5kwIHa2Qg0UCRdi5xubzLFc9dP5NFZodi/UdeY+Bl/6jnYNTAibZ3KRGcjANxG6RXaTybmu7QfzZL41vj5rsXfOdiy8Hv/xXEABn/wBGIG0cA==";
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
              let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        guard let player = try? AVAudioPlayer(data: data) else { return }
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
