# DURAK SQL database

## Technology

- Front end: native iOS app built with SwiftUI.
- Database: SQLite 3, embedded locally on the iPhone.
- Data access: Swift DurakDatabase layer using the system SQLite library.
- The database is local and works offline. No paid service, cloud subscription, or external server is required.

## What the app persists

- A game session is inserted when a new game starts.
- Accepted game actions are stored in game_moves; undo removes moves after the restored game-state move number.
- When a game finishes, the game outcome and each participant's final card count/result are updated.
- The Statistics & History screen reads saved data, updates the local player name, and can delete match history.

## Database objects

- Tables: players, games, game_participants, game_moves.
- View: player_game_stats.
- Indexes: completed game date, participant player ID, and game/move number.
- Constraints: primary keys, foreign keys (including the move actor's composite game/seat relationship), unique constraints, and CHECK constraints. Insert/update triggers enforce the move-actor relationship for existing databases created before that composite foreign key was added.
- Game creation and game completion use SQLite transactions so partial records are rolled back if any required row cannot be saved.
- The database file is stored in the app's Application Support directory and is not exposed to other apps.

## Files

- schema.sql — full DDL.
- queries.sql — dashboard, history, JOIN, view, aggregation, CRUD, and constraint examples.
- ERD.md — entities, keys, relationships, cardinalities, and business rules.
- normalization.md — 1NF, 2NF, 3NF, and functional dependencies.

## Demo sequence

1. Open Statistics & History before playing to show an empty database.
2. Finish a game against the bots.
3. Reopen Statistics & History and show the saved outcome and move count.
4. Change the player name to demonstrate UPDATE.
5. Clear match history to demonstrate DELETE.
6. Explain the ERD, foreign keys, constraints, indexes, view, and SQL queries from this folder.

The database is independent of the Durak rules engine: the game continues to run in memory, while the database records completed sessions and their actions. Database errors do not block card play; persistence is best-effort and remains local to this installation.
