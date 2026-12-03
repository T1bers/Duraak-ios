# DURAK database ERD

The diagram describes the local SQLite database used by the iOS app.

```mermaid
erDiagram
    PLAYERS ||--o{ GAME_PARTICIPANTS : joins
    GAMES ||--|{ GAME_PARTICIPANTS : contains
    GAMES ||--o{ GAME_MOVES : records

    PLAYERS {
        INTEGER id PK
        TEXT display_name
        TEXT player_type
        TEXT created_at
    }
    GAMES {
        INTEGER id PK
        TEXT started_at
        TEXT completed_at
        INTEGER player_count
        INTEGER deck_size
        INTEGER transfer_enabled
        TEXT outcome
    }
    GAME_PARTICIPANTS {
        INTEGER game_id PK,FK
        INTEGER seat PK
        INTEGER player_id FK
        INTEGER final_card_count
        TEXT result
    }
    GAME_MOVES {
        INTEGER id PK
        INTEGER game_id FK
        INTEGER move_number
        INTEGER actor_seat FK
        TEXT action
        TEXT card_label
        TEXT created_at
    }
```

## Relationships and cardinalities

- One player can participate in many games; each participant row belongs to one player.
- One game contains 2–4 participant rows; each participant row belongs to one game.
- One game can record many moves; each move belongs to exactly one game and its actor seat must reference a participant in that same game.
- game_participants resolves the many-to-many relationship between players and games.

## Business rules

1. A game has 2–4 players.
2. A game uses a 24-card or 36-card deck.
3. A seat number is between 0 and 3; seat 0 is the human player.
4. Each player can occupy only one seat in a particular game.
5. A move number is positive and unique inside one game.
6. Every move's (game_id, actor_seat) pair must reference an existing game participant; database triggers preserve this rule for older database files too.
7. Deleting a game cascades to its participant and move records.
8. Only completed games are included in the statistics dashboard.
