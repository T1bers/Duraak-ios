import XCTest
@testable import DurakCore

@MainActor
final class DurakDatabaseTests: XCTestCase {
    func testCompletedGameUpdatesStatisticsAndHistory() {
        let database = DurakDatabase(path: ":memory:")
        XCTAssertTrue(database.isReady)

        guard let gameID = database.startGame(playerCount: 2, deckSize: 36, transferEnabled: true) else {
            XCTFail("A valid game should be inserted")
            return
        }

        database.recordMove(gameID: gameID, moveNumber: 1, actorSeat: 0, action: "You attacks", cardLabel: "9♠")
        database.recordMove(gameID: gameID, moveNumber: 2, actorSeat: 1, action: "Bot 1 takes", cardLabel: nil)
        database.finishGame(gameID: gameID, durak: 1, finalCardCounts: [0, 4])

        let summary = database.summary()
        XCTAssertEqual(summary.gamesPlayed, 1)
        XCTAssertEqual(summary.wins, 1)
        XCTAssertEqual(summary.losses, 0)
        XCTAssertEqual(summary.draws, 0)
        XCTAssertEqual(summary.totalMoves, 2)

        let history = database.history()
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history[0].outcome, "win")
        XCTAssertEqual(history[0].playerCount, 2)
        XCTAssertEqual(history[0].deckSize, 36)
        XCTAssertEqual(history[0].moves, 2)
    }

    func testDrawIsStoredSeparatelyFromWinAndLoss() {
        let database = DurakDatabase(path: ":memory:")
        guard let gameID = database.startGame(playerCount: 4, deckSize: 24, transferEnabled: false) else {
            XCTFail("A valid four-player game should be inserted")
            return
        }

        database.finishGame(gameID: gameID, durak: nil, finalCardCounts: [2, 2, 1, 3])

        let summary = database.summary()
        XCTAssertEqual(summary.gamesPlayed, 1)
        XCTAssertEqual(summary.draws, 1)
        XCTAssertEqual(summary.wins, 0)
        XCTAssertEqual(summary.losses, 0)
    }

    func testSchemaRejectsInvalidPlayerCountAndDeckSize() {
        let database = DurakDatabase(path: ":memory:")
        XCTAssertFalse(database.executeForTesting("""
            INSERT INTO games(player_count, deck_size, transfer_enabled)
            VALUES (5, 36, 0);
            """))
        XCTAssertFalse(database.executeForTesting("""
            INSERT INTO games(player_count, deck_size, transfer_enabled)
            VALUES (2, 30, 0);
            """))
        XCTAssertFalse(database.executeForTesting("""
            INSERT INTO game_participants(game_id, player_id, seat)
            VALUES (999, 999, 0);
            """))
        XCTAssertEqual(database.summary().gamesPlayed, 0)
    }

    func testMoveMustBelongToARealParticipantInThatGame() {
        let database = DurakDatabase(path: ":memory:")
        guard let gameID = database.startGame(playerCount: 2, deckSize: 36, transferEnabled: false) else {
            XCTFail("A valid game should be inserted")
            return
        }

        database.recordMove(gameID: gameID, moveNumber: 1, actorSeat: 3,
                            action: "Invalid actor", cardLabel: nil)
        database.recordMove(gameID: gameID, moveNumber: 1, actorSeat: 1,
                            action: "Valid bot move", cardLabel: nil)
        database.finishGame(gameID: gameID, durak: 1, finalCardCounts: [0, 2])

        XCTAssertEqual(database.summary().totalMoves, 1)
        XCTAssertEqual(database.history().first?.moves, 1)
    }

    func testFinishGameRejectsIncompleteParticipantResultsWithoutPartialCompletion() {
        let database = DurakDatabase(path: ":memory:")
        guard let gameID = database.startGame(playerCount: 2, deckSize: 24, transferEnabled: false) else {
            XCTFail("A valid game should be inserted")
            return
        }

        database.finishGame(gameID: gameID, durak: 1, finalCardCounts: [0])
        XCTAssertTrue(database.history().isEmpty)

        database.finishGame(gameID: gameID, durak: 1, finalCardCounts: [0, 3])
        XCTAssertEqual(database.history().count, 1)
    }

    func testUndoRemovesMovesAfterRestoredMoveNumber() {
        let database = DurakDatabase(path: ":memory:")
        guard let gameID = database.startGame(playerCount: 2, deckSize: 24, transferEnabled: true) else {
            XCTFail("A valid game should be inserted")
            return
        }

        database.recordMove(gameID: gameID, moveNumber: 1, actorSeat: 0, action: "Attack", cardLabel: "9♥")
        database.recordMove(gameID: gameID, moveNumber: 2, actorSeat: 1, action: "Transfer", cardLabel: "9♣")
        database.removeMoves(after: 1, gameID: gameID)
        database.finishGame(gameID: gameID, durak: 0, finalCardCounts: [3, 0])

        XCTAssertEqual(database.summary().totalMoves, 1)
        XCTAssertEqual(database.history().first?.moves, 1)
    }

    func testProfileUpdateAndHistoryDeleteCRUD() {
        let database = DurakDatabase(path: ":memory:")
        guard let gameID = database.startGame(playerCount: 2, deckSize: 36, transferEnabled: false) else {
            XCTFail("A valid game should be inserted")
            return
        }
        database.finishGame(gameID: gameID, durak: 1, finalCardCounts: [0, 2])

        XCTAssertTrue(database.updateHumanPlayerName("Alan"))
        XCTAssertEqual(database.humanPlayerName(), "Alan")
        database.clearHistory()
        XCTAssertEqual(database.summary().gamesPlayed, 0)
        XCTAssertTrue(database.history().isEmpty)
    }
}
