import Foundation
import SQLite3

struct DatabaseSummary {
    var gamesPlayed = 0
    var wins = 0
    var losses = 0
    var draws = 0
    var totalMoves = 0

    var winRate: Int {
        let decided = wins + losses
        guard decided > 0 else { return 0 }
        return Int((Double(wins) / Double(decided) * 100).rounded())
    }
}

struct GameHistoryItem: Identifiable {
    let id: Int64
    let date: String
    let outcome: String
    let playerCount: Int
    let deckSize: Int
    let moves: Int
}

@MainActor
final class DurakDatabase {
    static let shared = DurakDatabase()
    private var connection: OpaquePointer?
    private(set) var isReady = false

    // Internal initializer also allows isolated in-memory databases in tests.
    init(path: String? = nil) {
        let databasePath: String
        if let path {
            databasePath = path
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let directory = base.appendingPathComponent("Durak", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            } catch {
                return
            }
            databasePath = directory.appendingPathComponent("durak.sqlite").path
        }

        guard sqlite3_open(databasePath, &connection) == SQLITE_OK else {
            if let connection { sqlite3_close(connection) }
            connection = nil
            return
        }

        sqlite3_busy_timeout(connection, 3000)
        isReady = execute("PRAGMA foreign_keys = ON;")
            && execute("PRAGMA journal_mode = WAL;")
            && execute(Self.schema)
        if isReady {
            _ = ensurePlayer(name: "You", type: "human")
        }
    }

    deinit {
        if let connection { sqlite3_close(connection) }
    }

    private static let schema = """
    CREATE TABLE IF NOT EXISTS players (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        display_name TEXT NOT NULL,
        player_type TEXT NOT NULL CHECK (player_type IN ('human', 'bot')),
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        UNIQUE(display_name, player_type)
    );

    CREATE TABLE IF NOT EXISTS games (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        started_at TEXT NOT NULL DEFAULT (datetime('now')),
        completed_at TEXT,
        player_count INTEGER NOT NULL CHECK (player_count BETWEEN 2 AND 4),
        deck_size INTEGER NOT NULL CHECK (deck_size IN (24, 36)),
        transfer_enabled INTEGER NOT NULL CHECK (transfer_enabled IN (0, 1)),
        outcome TEXT CHECK (outcome IN ('win', 'loss', 'draw'))
    );

    CREATE TABLE IF NOT EXISTS game_participants (
        game_id INTEGER NOT NULL REFERENCES games(id) ON DELETE CASCADE,
        player_id INTEGER NOT NULL REFERENCES players(id),
        seat INTEGER NOT NULL CHECK (seat BETWEEN 0 AND 3),
        final_card_count INTEGER NOT NULL DEFAULT 0 CHECK (final_card_count >= 0),
        result TEXT CHECK (result IN ('winner', 'durak', 'draw', 'not_finished')),
        PRIMARY KEY (game_id, seat),
        UNIQUE (game_id, player_id)
    );

    CREATE TABLE IF NOT EXISTS game_moves (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_id INTEGER NOT NULL REFERENCES games(id) ON DELETE CASCADE,
        move_number INTEGER NOT NULL CHECK (move_number > 0),
        actor_seat INTEGER NOT NULL CHECK (actor_seat BETWEEN 0 AND 3),
        action TEXT NOT NULL,
        card_label TEXT,
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        UNIQUE (game_id, move_number),
        FOREIGN KEY (game_id, actor_seat)
            REFERENCES game_participants(game_id, seat) ON DELETE CASCADE
    );

    -- Triggers also protect databases created by older app versions, where
    -- game_moves may not yet have the composite foreign key above.
    CREATE TRIGGER IF NOT EXISTS validate_game_move_participant_insert
    BEFORE INSERT ON game_moves
    WHEN NOT EXISTS (
        SELECT 1 FROM game_participants
        WHERE game_id = NEW.game_id AND seat = NEW.actor_seat
    )
    BEGIN
        SELECT RAISE(ABORT, 'move actor must be a participant in the game');
    END;

    CREATE TRIGGER IF NOT EXISTS validate_game_move_participant_update
    BEFORE UPDATE OF game_id, actor_seat ON game_moves
    WHEN NOT EXISTS (
        SELECT 1 FROM game_participants
        WHERE game_id = NEW.game_id AND seat = NEW.actor_seat
    )
    BEGIN
        SELECT RAISE(ABORT, 'move actor must be a participant in the game');
    END;

    CREATE INDEX IF NOT EXISTS idx_games_completed_at ON games(completed_at);
    CREATE INDEX IF NOT EXISTS idx_participants_player ON game_participants(player_id);
    CREATE INDEX IF NOT EXISTS idx_moves_game_number ON game_moves(game_id, move_number);

    CREATE VIEW IF NOT EXISTS player_game_stats AS
    SELECT
        p.id AS player_id,
        p.display_name,
        COUNT(g.id) AS games_played,
        COALESCE(SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'winner' THEN 1 ELSE 0 END), 0) AS wins,
        COALESCE(SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'durak' THEN 1 ELSE 0 END), 0) AS losses
    FROM players p
    LEFT JOIN game_participants gp ON gp.player_id = p.id
    LEFT JOIN games g ON g.id = gp.game_id AND g.completed_at IS NOT NULL
    WHERE p.player_type = 'human'
    GROUP BY p.id, p.display_name;
    """

    @discardableResult
    private func execute(_ sql: String) -> Bool {
        guard let connection else { return false }
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(connection, sql, nil, nil, &errorMessage)
        if let errorMessage { sqlite3_free(errorMessage) }
        return result == SQLITE_OK
    }

    // Exposes SQLite's native constraint result to the package's schema tests.
    func executeForTesting(_ sql: String) -> Bool {
        execute(sql)
    }

    private func prepare(_ sql: String) -> OpaquePointer? {
        guard let connection else { return nil }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(connection, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        return statement
    }

    private func bind(_ value: String, to index: Int32, in statement: OpaquePointer) {
        sqlite3_bind_text(statement, index, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }

    @discardableResult
    private func ensurePlayer(name: String, type: String) -> Int64? {
        if type == "human",
           let existing = prepare("SELECT id FROM players WHERE player_type = 'human' ORDER BY id LIMIT 1;") {
            let result: Int64? = sqlite3_step(existing) == SQLITE_ROW ? sqlite3_column_int64(existing, 0) : nil
            sqlite3_finalize(existing)
            if let result { return result }
        }

        guard let statement = prepare("""
            INSERT INTO players(display_name, player_type) VALUES(?, ?)
            ON CONFLICT(display_name, player_type) DO NOTHING;
            """) else { return nil }
        bind(name, to: 1, in: statement)
        bind(type, to: 2, in: statement)
        let inserted = sqlite3_step(statement) == SQLITE_DONE
        sqlite3_finalize(statement)
        guard inserted, let lookup = prepare("SELECT id FROM players WHERE display_name = ? AND player_type = ?;") else { return nil }
        bind(name, to: 1, in: lookup)
        bind(type, to: 2, in: lookup)
        let result: Int64? = sqlite3_step(lookup) == SQLITE_ROW ? sqlite3_column_int64(lookup, 0) : nil
        sqlite3_finalize(lookup)
        return result
    }

    func startGame(playerCount: Int, deckSize: Int, transferEnabled: Bool) -> Int64? {
        guard isReady, (2...4).contains(playerCount), [24, 36].contains(deckSize),
              execute("BEGIN IMMEDIATE;") else { return nil }

        guard let statement = prepare("""
            INSERT INTO games(player_count, deck_size, transfer_enabled)
            VALUES(?, ?, ?);
            """) else {
            _ = execute("ROLLBACK;")
            return nil
        }
        sqlite3_bind_int(statement, 1, Int32(playerCount))
        sqlite3_bind_int(statement, 2, Int32(deckSize))
        sqlite3_bind_int(statement, 3, transferEnabled ? 1 : 0)
        guard sqlite3_step(statement) == SQLITE_DONE, let connection else {
            sqlite3_finalize(statement)
            _ = execute("ROLLBACK;")
            return nil
        }
        sqlite3_finalize(statement)
        let gameID = sqlite3_last_insert_rowid(connection)

        for seat in 0..<playerCount {
            let name = seat == 0 ? "You" : "Bot \(seat)"
            let type = seat == 0 ? "human" : "bot"
            guard let playerID = ensurePlayer(name: name, type: type),
                  let participant = prepare("""
                    INSERT INTO game_participants(game_id, player_id, seat)
                    VALUES(?, ?, ?);
                    """) else {
                _ = execute("ROLLBACK;")
                return nil
            }
            sqlite3_bind_int64(participant, 1, gameID)
            sqlite3_bind_int64(participant, 2, playerID)
            sqlite3_bind_int(participant, 3, Int32(seat))
            let saved = sqlite3_step(participant) == SQLITE_DONE
            sqlite3_finalize(participant)
            guard saved else {
                _ = execute("ROLLBACK;")
                return nil
            }
        }

        guard execute("COMMIT;") else {
            _ = execute("ROLLBACK;")
            return nil
        }
        return gameID
    }
    func recordMove(gameID: Int64, moveNumber: Int, actorSeat: Int, action: String, cardLabel: String?) {
        guard isReady, moveNumber > 0,
              let statement = prepare("""
                INSERT OR REPLACE INTO game_moves(game_id, move_number, actor_seat, action, card_label)
                VALUES(?, ?, ?, ?, ?);
                """) else { return }
        sqlite3_bind_int64(statement, 1, gameID)
        sqlite3_bind_int(statement, 2, Int32(moveNumber))
        sqlite3_bind_int(statement, 3, Int32(actorSeat))
        bind(action, to: 4, in: statement)
        if let cardLabel { bind(cardLabel, to: 5, in: statement) } else { sqlite3_bind_null(statement, 5) }
        sqlite3_step(statement)
        sqlite3_finalize(statement)
    }

    func removeMoves(after moveNumber: Int, gameID: Int64) {
        guard let statement = prepare("DELETE FROM game_moves WHERE game_id = ? AND move_number > ?;") else { return }
        sqlite3_bind_int64(statement, 1, gameID)
        sqlite3_bind_int(statement, 2, Int32(max(0, moveNumber)))
        sqlite3_step(statement)
        sqlite3_finalize(statement)
    }

    func finishGame(gameID: Int64, durak: Int?, finalCardCounts: [Int]) {
        guard isReady, (2...4).contains(finalCardCounts.count),
              durak.map({ (0..<finalCardCounts.count).contains($0) }) ?? true,
              execute("BEGIN IMMEDIATE;") else { return }

        guard let countStatement = prepare("SELECT COUNT(*) FROM game_participants WHERE game_id = ?;") else {
            _ = execute("ROLLBACK;")
            return
        }
        sqlite3_bind_int64(countStatement, 1, gameID)
        let participantCount = sqlite3_step(countStatement) == SQLITE_ROW
            ? Int(sqlite3_column_int(countStatement, 0)) : -1
        sqlite3_finalize(countStatement)
        guard participantCount == finalCardCounts.count else {
            _ = execute("ROLLBACK;")
            return
        }

        let outcome = durak == nil ? "draw" : (durak == 0 ? "loss" : "win")
        guard let game = prepare("""
            UPDATE games SET completed_at = datetime('now'), outcome = ?
            WHERE id = ? AND completed_at IS NULL;
            """) else {
            _ = execute("ROLLBACK;")
            return
        }
        bind(outcome, to: 1, in: game)
        sqlite3_bind_int64(game, 2, gameID)
        let updated = sqlite3_step(game) == SQLITE_DONE && sqlite3_changes(connection) == 1
        sqlite3_finalize(game)
        guard updated else {
            _ = execute("ROLLBACK;")
            return
        }

        for (seat, cardCount) in finalCardCounts.enumerated() {
            guard let participant = prepare("""
                UPDATE game_participants
                SET final_card_count = ?, result = ?
                WHERE game_id = ? AND seat = ?;
                """) else {
                _ = execute("ROLLBACK;")
                return
            }
            sqlite3_bind_int(participant, 1, Int32(max(0, cardCount)))
            let result = durak == nil ? "draw" : (durak == seat ? "durak" : "winner")
            bind(result, to: 2, in: participant)
            sqlite3_bind_int64(participant, 3, gameID)
            sqlite3_bind_int(participant, 4, Int32(seat))
            let saved = sqlite3_step(participant) == SQLITE_DONE && sqlite3_changes(connection) == 1
            sqlite3_finalize(participant)
            guard saved else {
                _ = execute("ROLLBACK;")
                return
            }
        }

        guard execute("COMMIT;") else {
            _ = execute("ROLLBACK;")
            return
        }
    }
    func summary() -> DatabaseSummary {
        guard let statement = prepare("""
            SELECT
                COUNT(*),
                COALESCE(SUM(CASE WHEN outcome = 'win' THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN outcome = 'loss' THEN 1 ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN outcome = 'draw' THEN 1 ELSE 0 END), 0),
                (SELECT COUNT(*) FROM game_moves m
                 JOIN games completed_game ON completed_game.id = m.game_id
                 WHERE completed_game.completed_at IS NOT NULL)
            FROM games WHERE completed_at IS NOT NULL;
            """) else { return DatabaseSummary() }
        var value = DatabaseSummary()
        if sqlite3_step(statement) == SQLITE_ROW {
            value.gamesPlayed = Int(sqlite3_column_int(statement, 0))
            value.wins = Int(sqlite3_column_int(statement, 1))
            value.losses = Int(sqlite3_column_int(statement, 2))
            value.draws = Int(sqlite3_column_int(statement, 3))
            value.totalMoves = Int(sqlite3_column_int(statement, 4))
        }
        sqlite3_finalize(statement)
        return value
    }

    func history(limit: Int = 50) -> [GameHistoryItem] {
        guard let statement = prepare("""
            SELECT id, strftime('%Y-%m-%d %H:%M', started_at, 'localtime'),
                   COALESCE(outcome, 'in_progress'), player_count, deck_size,
                   (SELECT COUNT(*) FROM game_moves m WHERE m.game_id = games.id)
            FROM games WHERE completed_at IS NOT NULL
            ORDER BY id DESC LIMIT ?;
            """) else { return [] }
        sqlite3_bind_int(statement, 1, Int32(max(1, min(limit, 100))))
        var items: [GameHistoryItem] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let date = String(cString: sqlite3_column_text(statement, 1))
            let outcome = String(cString: sqlite3_column_text(statement, 2))
            items.append(GameHistoryItem(
                id: sqlite3_column_int64(statement, 0),
                date: date,
                outcome: outcome,
                playerCount: Int(sqlite3_column_int(statement, 3)),
                deckSize: Int(sqlite3_column_int(statement, 4)),
                moves: Int(sqlite3_column_int(statement, 5))
            ))
        }
        sqlite3_finalize(statement)
        return items
    }

    func humanPlayerName() -> String {
        guard let statement = prepare("SELECT display_name FROM players WHERE player_type = 'human' ORDER BY id LIMIT 1;") else { return "You" }
        let name = sqlite3_step(statement) == SQLITE_ROW ? String(cString: sqlite3_column_text(statement, 0)) : "You"
        sqlite3_finalize(statement)
        return name
    }

    func updateHumanPlayerName(_ name: String) -> Bool {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, cleanName.count <= 24,
              let statement = prepare("UPDATE players SET display_name = ? WHERE player_type = 'human';") else { return false }
        bind(cleanName, to: 1, in: statement)
        let success = sqlite3_step(statement) == SQLITE_DONE
        sqlite3_finalize(statement)
        return success
    }

    func clearHistory() {
        _ = execute("DELETE FROM games;")
    }
}
