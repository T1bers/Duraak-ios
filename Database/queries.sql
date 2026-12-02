-- 1. Overall player dashboard: games, wins, losses, draws, win rate.
SELECT
    COUNT(*) AS games_played,
    SUM(CASE WHEN outcome = 'win' THEN 1 ELSE 0 END) AS wins,
    SUM(CASE WHEN outcome = 'loss' THEN 1 ELSE 0 END) AS losses,
    SUM(CASE WHEN outcome = 'draw' THEN 1 ELSE 0 END) AS draws,
    ROUND(100.0 * SUM(CASE WHEN outcome = 'win' THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN outcome IN ('win', 'loss') THEN 1 ELSE 0 END), 0), 1) AS win_rate
FROM games
WHERE completed_at IS NOT NULL;

-- 2. Match history with move count (JOIN + aggregation).
SELECT g.id, g.started_at, g.outcome, g.player_count, g.deck_size,
       COUNT(m.id) AS move_count
FROM games g
LEFT JOIN game_moves m ON m.game_id = g.id
WHERE g.completed_at IS NOT NULL
GROUP BY g.id
ORDER BY g.started_at DESC;

-- 3. Participants and final results for one match (JOIN across three tables).
SELECT g.id AS game_id, p.display_name, gp.seat,
       gp.final_card_count, gp.result
FROM games g
JOIN game_participants gp ON gp.game_id = g.id
JOIN players p ON p.id = gp.player_id
WHERE g.id = ? ORDER BY gp.seat;

-- 4. Player profile summary using the database VIEW.
SELECT display_name, games_played, wins, losses
FROM player_game_stats
ORDER BY display_name;

-- 5. Most common move actions.
SELECT action, COUNT(*) AS action_count
FROM game_moves
GROUP BY action
ORDER BY action_count DESC;

-- 6. CRUD examples:
-- CREATE
INSERT INTO players(display_name, player_type) VALUES ('Guest', 'human');

-- READ
SELECT id, display_name, player_type FROM players ORDER BY id;

-- UPDATE
UPDATE players SET display_name = 'Alan' WHERE player_type = 'human';

-- DELETE (participant and move records cascade from the game).
DELETE FROM games WHERE id = ?;

-- Constraint examples (these statements must fail):
-- INSERT INTO games(player_count, deck_size, transfer_enabled) VALUES (5, 36, 0);
-- CHECK constraint: player_count must be between 2 and 4.
-- INSERT INTO games(player_count, deck_size, transfer_enabled) VALUES (2, 30, 0);
-- CHECK constraint: deck_size must be 24 or 36.
