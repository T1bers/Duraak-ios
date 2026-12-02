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
    UNIQUE (game_id, move_number)
);

CREATE INDEX idx_games_completed_at ON games(completed_at);
CREATE INDEX idx_participants_player ON game_participants(player_id);
CREATE INDEX idx_moves_game_number ON game_moves(game_id, move_number);

CREATE VIEW player_game_stats AS
SELECT p.id AS player_id, p.display_name,
       COUNT(g.id) AS games_played,
       SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'winner' THEN 1 ELSE 0 END) AS wins,
       SUM(CASE WHEN g.id IS NOT NULL AND gp.result = 'durak' THEN 1 ELSE 0 END) AS losses
FROM players p
LEFT JOIN game_participants gp ON gp.player_id = p.id
LEFT JOIN games g ON g.id = gp.game_id AND g.completed_at IS NOT NULL
WHERE p.player_type = 'human'
GROUP BY p.id, p.display_name;
