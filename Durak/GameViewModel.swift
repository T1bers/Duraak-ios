import SwiftUI

@MainActor
final class GameVM: ObservableObject {
    @Published var state: GameState
    @Published var thinking = false
    @Published var message = "Your turn"
    @Published var remainingTime = 0
    // Incremented on replay so GameView can reset and animate a fresh deal.
    @Published private(set) var restartGeneration = 0

    private(set) var history = Stack<GameState>()
    let playerCount: Int
    let budget: Double
    let cheaterMode: Bool
    let playerTimeout: Int
    let deckSize: Int
    let transferEnabled: Bool
    let drawOnMoveLimit: Bool
    let throwInScope: ThrowInScope
    private var token = 0
    private var forceFairNextBotMove = false
    private let database = DurakDatabase.shared
    private var databaseGameID: Int64?
    private var botNames: [String] = []
    private var didPlayEndFanfare = false
    private static let availableBotNames = ["Ruslan", "Shashli", "Macan"]

    init(players: Int, budget: Double, cheaterMode: Bool = false, playerTimeout: Int = 30, deckSize: Int = 36, transferEnabled: Bool = false, drawOnMoveLimit: Bool = true, throwInScope: ThrowInScope = .neighbors) {
        self.playerCount = players
        self.budget = budget
        self.cheaterMode = cheaterMode
        self.playerTimeout = playerTimeout
        self.deckSize = deckSize
        self.transferEnabled = transferEnabled
        self.drawOnMoveLimit = drawOnMoveLimit
        self.throwInScope = throwInScope
        self.botNames = Self.availableBotNames.shuffled()
        self.state = GameState.newGame(players: players, deckSize: deckSize, transferEnabled: transferEnabled, drawOnMoveLimit: drawOnMoveLimit, throwInScope: throwInScope)
        self.message = tr("Your turn")
        self.databaseGameID = database.startGame(playerCount: players, deckSize: deckSize, transferEnabled: transferEnabled)
        schedule()
    }

    private func tr(_ key: String, _ args: CVarArg...) -> String {
        let language = UserDefaults.standard.string(forKey: "durak.app.language") ?? "en"
        let bundle: Bundle
        if language == "ru", let path = Bundle.main.path(forResource: "ru", ofType: "lproj"), let localizedBundle = Bundle(path: path) {
            bundle = localizedBundle
        } else {
            bundle = .main
        }
        let format = bundle.localizedString(forKey: key, value: key, table: nil)
        return args.isEmpty ? format : String(format: format, locale: Locale(identifier: language), arguments: args)
    }

    func name(_ p: Int) -> String {
        guard p > 0 else { return tr("You") }

        // Keep bot labels deterministic in both languages. The generic
        // localization lookup previously allowed Russian bot labels to leak
        // into the English game screen when the language changed.
        let language = UserDefaults.standard.string(forKey: "durak.app.language") ?? "en"
        let prefix = language == "ru" ? "[БОТ]" : "[BOT]"

        guard p <= botNames.count else {
            let fallback = language == "ru" ? "Бот" : "Bot"
            return "\(prefix) \(fallback) \(p)"
        }

        let englishName = botNames[p - 1]
        let displayName: String
        if language == "ru" {
            switch englishName {
            case "Ruslan": displayName = "Руслан"
            case "Shashli": displayName = "Шашли"
            case "Macan": displayName = "Макан"
            default: displayName = englishName
            }
        } else {
            displayName = englishName
        }
        return "\(prefix) \(displayName)"
    }

    /// Asset catalog image for the bot currently assigned to this seat.
    func avatarAssetName(_ p: Int) -> String {
        guard p > 0, p <= botNames.count else { return "shashli" }
        return botNames[p - 1].lowercased()
    }

    func durakLabel(_ player: Int) -> String {
        tr("Durak: %@", name(player))
    }

    var canUndo: Bool { !history.isEmpty && !state.over }

    /// Invalidates pending bot/timer tasks before leaving the game screen.
    func cancelPendingWork() {
        token += 1
        thinking = false
        GameFeedback.endSession()
    }

    func humanPlay(_ card: Card) {
        guard !state.over else { return }
        if state.actor == 0 {
            for move in state.legalMoves() {
                if move == .attack(card) || move == .defend(state.firstUndefended, card) || move == .transfer(card) {
                    perform(move)
                    return
                }
            }
        }
        // An eligible human attacker can throw in during the bot defender's turn.
        history.push(state)
        if state.playHumanThrowIn(card, by: 0) {
            GameFeedback.playCard(isTrump: card.suit == state.trump)
            token += 1
            message = tr("You throw in %@", card.label)
            recordDatabaseMove(actor: 0, action: message, card: card)
            schedule()
            return
        }
        _ = history.pop()
        message = tr("You cannot play this card")
    }
    func humanDefend(_ card: Card) {
        guard state.actor == 0 else { return }
        let index = state.firstUndefended
        let move = Move.defend(index, card)
        guard state.legalMoves().contains(move) else {
            message = tr("This card cannot beat the attack")
            return
        }
        perform(move)
    }

    /// Explicitly throw in a matching-rank card without letting humanPlay()
    /// reinterpret it as a defense against the first undefended attack.
    func humanThrowIn(_ card: Card) {
        guard !state.over else { return }
        history.push(state)
        guard state.playHumanThrowIn(card, by: 0) else {
            _ = history.pop()
            message = tr("You cannot throw in this card")
            return
        }
        GameFeedback.playCard(isTrump: card.suit == state.trump)
        token += 1
        message = tr("You throw in %@", card.label)
        recordDatabaseMove(actor: 0, action: message, card: card)
        schedule()
    }

    func humanTransfer(_ card: Card) {
        guard state.actor == 0 else { return }
        let move = Move.transfer(card)
        guard state.legalMoves().contains(move) else {
            message = tr("This card cannot transfer the attack")
            return
        }
        perform(move)
    }

    func humanTake() { if state.actor == 0 && state.legalMoves().contains(.take) { perform(.take) } }
    func humanPass() { if state.actor == 0 && state.legalMoves().contains(.pass) { perform(.pass) } }

    func challengeCheat(at tableIndex: Int) {
        guard state.cheatingTableIndex == tableIndex, state.challengeCheat() else { return }
        token += 1
        forceFairNextBotMove = true
        message = tr("Cheating caught! The card was returned.")
        schedule()
    }

    func undo() {
        guard canUndo else { return }
        token += 1
        thinking = false
        state = history.pop()
        if let databaseGameID { database.removeMoves(after: state.moveCount, gameID: databaseGameID) }
        message = tr("Move undone")
        schedule()
    }

    func restart() {
        botNames = Self.availableBotNames.shuffled()
        didPlayEndFanfare = false
        // In Durak, the next opening attack comes from the player immediately
        // after the previous Durak. On a draw, choose a fresh random starter.
        let nextStarter = state.durak.map { ($0 + 1) % playerCount }
        restartGeneration += 1
        token += 1
        thinking = false
        history.removeAll()
        state = GameState.newGame(
            players: playerCount,
            deckSize: deckSize,
            transferEnabled: transferEnabled,
            drawOnMoveLimit: drawOnMoveLimit,
            throwInScope: throwInScope,
            startingPlayer: nextStarter
        )
        message = tr("New game")
        databaseGameID = database.startGame(playerCount: playerCount, deckSize: deckSize, transferEnabled: transferEnabled)
        schedule()
    }

    private func describe(_ m: Move, by p: Int) -> String {
        switch m {
        case .attack(let c): return tr("%@ attacks with %@", name(p), c.label)
        case .defend(_, let c): return tr("%@ beats with %@", name(p), c.label)
        case .transfer(let c): return tr("%@ transfers with %@", name(p), c.label)
        case .take: return tr("%@ takes the cards", name(p))
        case .pass: return state.defenderTaking ? tr("%@ takes the cards", name(state.defender)) : tr("All cards beaten")
        }
    }

    private func perform(_ m: Move, record: Bool = true) {
        let actor = state.actor
        if record && actor == 0 { history.push(state) }
        message = describe(m, by: actor)
        if case .take = m {
            GameFeedback.playPickup()
        } else if let playedCard = card(for: m) {
            GameFeedback.playCard(isTrump: playedCard.suit == state.trump)
        } else {
            GameFeedback.playTurnHaptic()
        }
        token += 1
        state.apply(m)
        recordDatabaseMove(actor: actor, action: message, card: card(for: m))
        schedule()
    }

    private func card(for move: Move) -> Card? {
        switch move {
        case .attack(let card), .transfer(let card): return card
        case .defend(_, let card): return card
        case .take, .pass: return nil
        }
    }

    private func recordDatabaseMove(actor: Int, action: String, card: Card?) {
        guard let databaseGameID else { return }
        database.recordMove(gameID: databaseGameID, moveNumber: state.moveCount,
                            actorSeat: actor, action: action, cardLabel: card?.label)
    }

    private func finishDatabaseGame() {
        guard let databaseGameID else { return }
        database.finishGame(gameID: databaseGameID, durak: state.durak,
                            finalCardCounts: state.hands.map { $0.count })
        self.databaseGameID = nil
    }

    private func schedule() {
        guard !state.over else {
            thinking = false
            if !didPlayEndFanfare {
                didPlayEndFanfare = true
                if let durak = state.durak {
                    GameFeedback.playFanfare(won: durak != 0)
                }
            }
            finishDatabaseGame()
            return
        }
        let actor = state.actor
        let myToken = token
        if actor == 0 {
            thinking = false
            remainingTime = playerTimeout
            Task {
                for second in stride(from: playerTimeout, through: 1, by: -1) {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    guard myToken == token, !state.over, state.actor == 0 else { return }
                    remainingTime = second - 1
                }
                guard myToken == token, !state.over, state.actor == 0 else { return }
                token += 1
                state.over = true
                state.durak = 0
                message = tr("Time is up. You lose this game.")
                thinking = false
                didPlayEndFanfare = true
                GameFeedback.playFanfare(won: false)
                finishDatabaseGame()
            }
            let moves = state.legalMoves()
            if moves.count == 1, case .pass = moves[0] {
                Task {
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    guard myToken == token else { return }
                    perform(.pass, record: false)
                }
            }
            return
        }

        thinking = true
        message = tr("%@ is considering its move…", name(actor))
        let snapshot = state
        let budget = self.budget

        // Keep the decision visibly deliberate. The Monte Carlo calculation still
        // runs off the main thread, and the minimum delay prevents instant bot turns.
        Task {
            let startedAt = DispatchTime.now().uptimeNanoseconds
            let delayRange: ClosedRange<UInt64> = budget < 0.3 ? 700_000_000...1_100_000_000 : (budget < 0.7 ? 1_100_000_000...1_700_000_000 : 1_600_000_000...2_200_000_000)
            let minimumThinkTime = UInt64.random(in: delayRange)

            // Cheater mode is a hidden, occasional rule violation. Bots do not
            // inspect other hands; they only sometimes throw an off-rank card.
            let caughtLastTime = forceFairNextBotMove
            forceFairNextBotMove = false
            var cheatCard: Card? = nil
            if cheaterMode, !caughtLastTime, snapshot.table.count > 0,
               snapshot.table.count < snapshot.roundLimit,
               Double.random(in: 0...1) < 0.16 {
                let candidates = snapshot.hands[actor].toArray().filter { !snapshot.tableRanks.contains($0.rank) }
                cheatCard = candidates.randomElement()
            }

            let move: Move? = await Task.detached(priority: .userInitiated) {
                if cheatCard == nil {
                    return MonteCarlo.chooseMove(state: snapshot, player: actor, timeBudget: budget)
                }
                return nil
            }.value

            let elapsed = DispatchTime.now().uptimeNanoseconds - startedAt
            if elapsed < minimumThinkTime {
                try? await Task.sleep(nanoseconds: minimumThinkTime - elapsed)
            }

            guard myToken == token else { return }
            guard !state.over, state.actor == actor else {
                thinking = false
                return
            }

            thinking = false
            if let cheatCard, state.playCheat(cheatCard, by: actor) {
                message = tr("%@ added a card…", name(actor))
                GameFeedback.playCard(isTrump: cheatCard.suit == state.trump)
                recordDatabaseMove(actor: actor, action: message, card: cheatCard)
                token += 1
                schedule()
                return
            }

            // Never let a stale or invalid AI result silently consume a bot turn.
            // This was the source of an occasional "bot does nothing" stall:
            // GameState.apply(_:) rejects illegal moves without changing state.
            let currentLegalMoves = state.legalMoves()
            let selectedMove: Move?
            if let move, currentLegalMoves.contains(move) {
                selectedMove = move
            } else {
                // Monte Carlo works on a snapshot. If the live state changed or
                // the search returned an unusable move, immediately choose a
                // legal fallback from the current state instead of getting stuck.
                selectedMove = currentLegalMoves.first
            }

            if let selectedMove {
                perform(selectedMove)
            } else {
                // A reachable turn should always have at least one legal action.
                // Recover defensively rather than repeatedly scheduling a bot
                // that cannot make progress.
                if state.undefendedCount > 0 && state.actor == state.defender {
                    message = tr("%@ takes the cards", name(actor))
                    state.apply(.take)
                    token += 1
                    schedule()
                } else if !state.table.isEmpty {
                    message = tr("%@ passes", name(actor))
                    state.apply(.pass)
                    token += 1
                    schedule()
                } else {
                    state.over = true
                    state.durak = nil
                    message = tr("Game ended because no legal move was available.")
                    finishDatabaseGame()
                }
            }
        }
    }
}
