import SwiftUI

@MainActor
struct StatisticsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var summary = DatabaseSummary()
    @State private var games: [GameHistoryItem] = []
    @State private var playerName = "You"
    @State private var nameDraft = "You"
    @State private var showClearConfirmation = false
    @State private var databaseAvailable = true
    @State private var notice: String?

    private let database = DurakDatabase.shared

    var body: some View {
        NavigationStack {
            ZStack {
                Table.background
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(localized("YOUR DURAK RECORD"))
                                .font(.system(size: 12, weight: .bold)).tracking(2)
                                .foregroundColor(Palette.gold)
                            Text(localized("Statistics")).font(.system(size: 32, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text(localized("Your completed games are saved on this device."))
                                .font(.subheadline).foregroundColor(.white.opacity(0.58))
                        }

                        if !databaseAvailable {
                            Label(localized("Local database could not be opened."), systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline).foregroundColor(.orange)
                                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Glass.panel, in: RoundedRectangle(cornerRadius: 16))
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            metric("GAMES", value: "\(summary.gamesPlayed)", symbol: "rectangle.stack.fill")
                            metric("WIN RATE", value: "\(summary.winRate)%", symbol: "chart.line.uptrend.xyaxis")
                            metric("WINS", value: "\(summary.wins)", symbol: "trophy.fill")
                            metric("LOSSES", value: "\(summary.losses)", symbol: "xmark.circle.fill")
                        }

                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(localized("TOTAL MOVES")).font(.caption.weight(.bold)).tracking(1).foregroundColor(.white.opacity(0.55))
                                Text("\(summary.totalMoves)").font(.title2.bold()).foregroundColor(.white)
                            }
                            Spacer()
                            Image(systemName: "arrow.left.arrow.right")
                                .font(.title2).foregroundColor(Palette.gold)
                        }
                        .padding(16)
                        .background(Glass.panel, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.10), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 10) {
                            Text(localized("PLAYER PROFILE")).font(.caption.weight(.bold)).tracking(1.4).foregroundColor(Palette.gold)
                            HStack(spacing: 10) {
                                TextField(localized("Player name"), text: $nameDraft)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled()
                                    .padding(12)
                                    .background(Color.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                                    .foregroundColor(.white)
                                Button(localized("SAVE")) {
                                    if database.updateHumanPlayerName(nameDraft) {
                                        playerName = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                        notice = localized("Player name updated.")
                                    } else {
                                        notice = localized("Enter a name up to 24 characters.")
                                    }
                                }
                                .font(.caption.weight(.black)).foregroundColor(Palette.navy)
                                .padding(.horizontal, 14).padding(.vertical, 13)
                                .background(Palette.gold, in: Capsule())
                            }
                            Text(String(format: localized("Profile: %@"), playerName)).font(.caption).foregroundColor(.white.opacity(0.48))
                        }
                        .padding(16)
                        .background(Glass.panel, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.10), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(localized("MATCH HISTORY")).font(.caption.weight(.bold)).tracking(1.4).foregroundColor(Palette.gold)
                                Spacer()
                                Button(localized("CLEAR")) { showClearConfirmation = true }
                                    .font(.caption.weight(.bold)).foregroundColor(.red.opacity(0.9))
                                    .disabled(games.isEmpty)
                            }
                            if games.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "clock.arrow.circlepath").font(.title2).foregroundColor(.white.opacity(0.35))
                                    Text(localized("No completed games yet")).font(.subheadline.weight(.semibold)).foregroundColor(.white.opacity(0.75))
                                    Text(localized("Finish a game and it will appear here."))
                                        .font(.caption).foregroundColor(.white.opacity(0.45))
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 28)
                                .background(Glass.panel, in: RoundedRectangle(cornerRadius: 16))
                            } else {
                                ForEach(games) { game in
                                    historyRow(game)
                                }
                            }
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 125)
                }
            }
            .navigationTitle(localized("Statistics"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .confirmationDialog(localized("Delete all saved game history?"), isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button(localized("Delete History"), role: .destructive) {
                    database.clearHistory()
                    refresh()
                }
                Button(localized("Cancel"), role: .cancel) {}
            } message: {
                Text(localized("This deletes saved games and their move records from this device."))
            }
            .alert(localized("Statistics"), isPresented: Binding(
                get: { notice != nil },
                set: { if !$0 { notice = nil } }
            )) {
                Button(localized("OK"), role: .cancel) { notice = nil }
            } message: {
                Text(notice ?? "")
            }
            .onAppear { refresh() }
        }
        .preferredColorScheme(.dark)
    }

    private func localized(_ key: String, _ args: CVarArg...) -> String {
        let language = UserDefaults.standard.string(forKey: "durak.app.language") ?? "en"
        guard language == "ru",
              let path = Bundle.main.path(forResource: "ru", ofType: "lproj"),
              let bundle = Bundle(path: path) else { return args.isEmpty ? key : String(format: key, arguments: args) }
        let format = bundle.localizedString(forKey: key, value: key, table: nil)
        return args.isEmpty ? format : String(format: format, locale: Locale(identifier: language), arguments: args)
    }

    private func refresh() {
        databaseAvailable = database.isReady
        summary = database.summary()
        games = database.history()
        playerName = database.humanPlayerName()
        nameDraft = playerName
    }

    private func metric(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol).font(.title3).foregroundColor(Palette.gold)
            Text(value).font(.system(size: 27, weight: .black, design: .rounded)).foregroundColor(.white)
            Text(localized(title)).font(.caption2.weight(.bold)).tracking(1).foregroundColor(.white.opacity(0.52))
        }
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
        .padding(15)
        .background(Glass.panel, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.10), lineWidth: 1))
    }

    private func historyRow(_ game: GameHistoryItem) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(outcomeColor(game.outcome).opacity(0.16)).frame(width: 42, height: 42)
                Image(systemName: outcomeSymbol(game.outcome))
                    .font(.system(size: 16, weight: .bold)).foregroundColor(outcomeColor(game.outcome))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(outcomeTitle(game.outcome)).font(.subheadline.weight(.bold)).foregroundColor(.white)
                Text(game.date).font(.caption).foregroundColor(.white.opacity(0.5))
                Text(String(format: localized("Players: %d · deck: %d cards · moves: %d"), game.playerCount, game.deckSize, game.moves))
                    .font(.caption2).foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 4)
            Text("#\(game.id)").font(.caption2.monospacedDigit()).foregroundColor(.white.opacity(0.35))
        }
        .padding(13)
        .background(Glass.panel, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func outcomeTitle(_ outcome: String) -> String {
        switch outcome {
        case "win": return localized("Victory")
        case "loss": return localized("Defeat")
        default: return localized("Draw")
        }
    }

    private func outcomeSymbol(_ outcome: String) -> String {
        switch outcome {
        case "win": return "trophy.fill"
        case "loss": return "xmark"
        default: return "equal"
        }
    }

    private func outcomeColor(_ outcome: String) -> Color {
        switch outcome {
        case "win": return Palette.gold
        case "loss": return .red
        default: return .cyan
        }
    }
}
