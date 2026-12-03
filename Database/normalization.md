# DURAK relational normalization

The relational schema is normalized to Third Normal Form (3NF).

## Initial unnormalized record

A single spreadsheet-style game record might contain the game date, deck size, transfer setting, player names, each player's result, and a repeating list of moves. Repeating player and move groups make the record difficult to update and query.

## First Normal Form (1NF)

- Store one scalar value in each column.
- Store one participant per row in game_participants.
- Store one move per row in game_moves.
- Do not store comma-separated player names or move histories in a single field.

## Second Normal Form (2NF)

The participant relation has the composite key (game_id, seat). Participant-specific attributes (player_id, final_card_count, result) depend on the complete key. Player names are moved to players, because a name depends on player_id, not on the whole participant key.

The move relation uses id as its primary key and has a unique constraint on (game_id, move_number). Move details depend on the move row, not on a partial key.

## Third Normal Form (3NF)

- Game attributes (started_at, completed_at, player_count, deck_size, transfer_enabled, outcome) depend on games.id.
- Player attributes (display_name, player_type, created_at) depend on players.id.
- Participant result data depends on (game_id, seat).
- Move data depends on game_moves.id.

No non-key attribute is stored in a table where it depends transitively on another non-key attribute. Player names are not copied into each game row; participant rows reference the player by foreign key.

## Functional dependencies

- players.id -> display_name, player_type, created_at
- games.id -> started_at, completed_at, player_count, deck_size, transfer_enabled, outcome
- (game_participants.game_id, game_participants.seat) -> player_id, final_card_count, result
- game_moves.id -> game_id, move_number, actor_seat, action, card_label, created_at
- (game_moves.game_id, game_moves.move_number) -> actor_seat, action, card_label, created_at

The player_game_stats view is derived from normalized base tables and does not duplicate stored player or game facts.
