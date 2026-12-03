PRAGMA foreign_keys = ON;

CREATE TABLE players (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    display_name TEXT NOT NULL,
    player_type TEXT NOT NULL CHECK (player_type IN ('human', 'bot')),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (display_name, player_type)
);

CREATE TABLE games (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at TEXT NOT NULL DEFAULT (datetime('now')),
    completed_at TEXT,
    player_count INTEGER NOT NULL CHECK (player_count BETWEEN 2 AND 4),
    deck_size INTEGER NOT NULL CHECK (deck_size IN (24, 36)),
    transfer_enabled INTEGER NOT NULL CHECK (transfer_enabled IN (0, 1)),
    outcome TEXT CHECK (outcome IN ('win', 'loss', 'draw'))
);

CREATE TABLE game_participants (
    game_id INTEGER NOT NULL REFERENCES games(id) ON DELETE CASCADE,
    player_id INTEGER NOT NULL REFERENCES players(id),
    seat INTEGER NOT NULL CHECK (seat BETWEEN 0 AND 3),
    final_card_count INTEGER NOT NULL DEFAULT 0 CHECK (final_card_count >= 0),
    result TEXT CHECK (result IN ('winner', 'durak', 'draw', 'not_finished')),
    PRIMARY KEY (game_id, seat),
    UNIQUE (game_id, player_id)
);

CREATE TABLE game_moves (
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

-- These triggers enforce the same rule for databases upgraded from older schemas.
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

CREATE INDEX idx_games_completed_at ON games(completed_at);
CREATE INDEX idx_participants_player ON game_participants(player_id);
CREATE INDEX idx_moves_game_number ON game_moves(game_id, move_number);

CREATE VIEW player_game_stats AS
SELECT p.id AS player_id, p.display_name,
       COUNT(g.id) AS games_played,
       COALESCE(SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'winner' THEN 1 ELSE 0 END), 0) AS wins,
       COALESCE(SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'durak' THEN 1 ELSE 0 END), 0) AS losses
FROM players p
LEFT JOIN game_participants gp ON gp.player_id = p.id
LEFT JOIN games g ON g.id = gp.game_id AND g.completed_at IS NOT NULL
WHERE p.player_type = 'human'
GROUP BY p.id, p.display_name;
