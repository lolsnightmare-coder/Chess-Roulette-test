# Architecture

This file explains how Chess Roulette is built. It is for a reader who wants
to change the game.

The rule for the whole project: game data is plain Lua. Only the UI touches
LÖVE. That rule lets every test run in a terminal without a window.

---

## 1. Layers

```
main.lua
   |
src/ui/app.lua            screen router, mouse, keys, results
   |
   +-- src/ui/*           drawing only: theme, board, hand, menu, screens
   |
   +-- src/match.lua      one game: board + hands + effects + clock
          |
          +-- src/chess.lua    board and legal moves
          +-- src/cards.lua    card data and card effects
          +-- src/bot.lua      move choice and card choice
          +-- src/replay.lua   move list and PGN
          +-- src/hint.lua     one good move for the player
   |
   +-- src/profile.lua        rating, XP, totals
   +-- src/achievements.lua   24 goals
   +-- src/campaign.lua       eight stages
   +-- src/puzzles.lua        six positions
   +-- src/settings.lua       checked user options
```

A file in this list never calls `love.*` unless it is under `src/ui/`. The two
tests `run_cards.lua` and `run_core.lua` load the data files directly.

---

## 2. The chess board

`src/chess.lua` stores the board as a flat table of 64 squares.

- `sq = (rank - 1) * 8 + file`
- `a1 = 1`, `h1 = 8`, `a8 = 57`, `h8 = 64`
- A piece is two letters: colour and type. `"wp"` is a white pawn, `"bk"` is
  a black king.

Important functions:

| Function | Use |
| --- | --- |
| `Chess.fromFen(fen)` | build a board from 6 FEN fields |
| `Chess.movesFrom(s, sq)` | the moves of one piece |
| `Chess.moves(s)` | every move for the side to move |
| `Chess.findMove(s, from, to)` | find one move by its squares |
| `Chess.applyMove(s, move)` | the trusted apply; it copies the board |
| `Chess.apply(s, move)` | checked apply; refuses a bad move |
| `Chess.winner(s)` | a colour when one king is gone |
| `Chess.result(s)` | winner, `"draw"` or nil |
| `Chess.clone(s)` | a full copy of the state |
| `Chess.parseSquare(name)` | `"e4"` -> square number |
| `Chess.squareName(sq)` | square number -> `"e4"` |

There is no check rule in the engine. A king can stand next to an enemy
piece, and the enemy can take it.

---

## 3. The card system

`src/cards.lua` has one table, `Cards.all`, with one row per card.

```lua
{
    id = "storm", name = "Storm", type = ABILITY, tier = 3,
    desc = "Remove two enemy pawns from the board.",
    targets = {"enemyPawn", "enemyPawn"},
    apply = function(m, colour, squares)
        -- change the match m and return true, or false and a reason
    end,
}
```

The fields:

- `id` is the save name. Never change an id after a release.
- `type` is `Cards.ABILITY` or `Cards.CURSE`.
- `tier` is the first tier where the card can appear.
- `targets` is the list of square kinds the player must click. An empty list
  means the card needs no click.
- `free` (optional) means the card does not use the turn.
- `apply` changes a copy of the match. It must return `false, reason` when the
  card cannot work.

### Target kinds

`Cards.targetSquares(m, colour, kind)` turns a kind into a list of squares:

| Kind | Squares |
| --- | --- |
| `empty` | empty squares |
| `any` | every square |
| `ownPiece` | your pieces |
| `ownNonKing` | your pieces, not the king |
| `ownPawn` | your pawns |
| `enemyNonKing` | enemy pieces, not the king |
| `enemyPawn` | enemy pawns |
| `emptyHome` | empty squares on your first two ranks |
| `ownPawnHigh` | your pawns that are close to promotion |
| `emptyNext` | empty squares; `apply` checks the distance |

`Cards.checkTargets` checks the count and the kind of every click before the
effect runs. A card never sees a square that does not fit.

### The draw

`Cards.offer(tier)` picks one ability, one curse and one random card from the
ready pool, then mixes the three. The ready pool is every card with an
`apply` function, so a half-written card can never appear in a game.

---

## 4. The match

`src/match.lua` holds the state of one game.

```
m.chess        the board state
m.hands        cards in each hand
m.effects      timers and one-turn flags for each colour
m.lost         pieces each colour lost, for Revive and Second Wind
m.prior        full snapshots, one per turn, for Rewind
m.lastMove     the last chess move
m.pending      the open draw, if one is open
m.queue        colours that wait for a draw
m.nextDraw     the move number of the next clock draw
m.cardsOn      false for a card-free game
```

### Timers

`Match.finishTurn` does four things in this order:

1. Clear the "next move" flags of the player who moved.
2. Tick that player's timers down by one.
3. Apply `Skip` (pass the turn again) if the flag is set.
4. Open a clock draw if the move number reached `nextDraw`.

A card that costs the turn flips `chess.turn` by hand, then calls
`finishTurn`. A card is not a chess move, so the move counters do not change.

### Legal moves

`Match.legalMoves` starts from `Chess.moves`, then removes moves that break a
card effect: frozen pieces, a safe king, shielded pieces, a pawn-only turn, a
no-capture turn, a same-piece turn and the narrowed files. It adds the moves
of a spied enemy piece.

This is why both the player and the bot can only pick from this list. A card
effect can never be bypassed by a direct chess move.

---

## 5. The bot

`src/bot.lua` has five levels. A level is a search depth and a chance to
blunder.

| Elo | Depth | Blunder chance |
| --- | --- | --- |
| 600 | 1 | 1/3 |
| 900 | 1 | 1/5 |
| 1200 | 2 | 1/10 |
| 1600 | 3 | 1/25 |
| 2000 | 4 | 1/100 |

The search is alpha-beta with move ordering. Captures come first, so the cut
is better. At the leaves, `Bot.quiesce` looks only at captures for one more
ply. That stops the bot from judging a position in the middle of a trade.

`Bot.tryUseCard` looks at the bot's own hand only. It uses a card when the
card wins material or saves the king. Low levels use cards at random and
sometimes waste a curse. The bot never reads the other hand.

---

## 6. Profile, XP and rating

`src/profile.lua` uses the normal Elo formula:

```
expected = 1 / (1 + 10 ^ ((foe - my) / 400))
new      = my + K * (score - expected)
```

`K` is 40 for the first ten games, then 32, then 24 above 1600, then 16 above
2100. The rating stops at 100.

XP comes from a finished game:

- 12 for any game
- 45 more for a win, 18 for a draw
- 15 more for a win in 30 moves or less
- 10 more for a win with no cards
- 15 more for a win after a curse
- 25 for each new achievement

The title is the last row in `Profile.TITLES` whose XP you have.

---

## 7. Achievements

`src/achievements.lua` is a list of rows:

```lua
{id = "first_win", name = "First Blood", desc = "Win one game.",
 test = function(p) return p.wins >= 1 end}
```

`Achievements.check(p)` runs every test that is not saved yet. A true test
marks itself in `p.achievements` and returns the row. The caller shows the
name and saves the profile. A test runs inside `pcall`, so a bad test cannot
stop the game.

---

## 8. Campaign and puzzles

`src/campaign.lua` is a fixed list of eight stages. The profile stores
`flags.campaignBest` (the longest run of wins from stage 1) and
`flags.campaignWins` (one flag per stage). A stage is open when its number is
`best + 1`.

`src/puzzles.lua` is a fixed list of six FEN positions with one answer. The
answer is in square names. `Puzzles.verifyAll` loads every FEN and applies
every answer, so a broken puzzle fails a test, not a player.

A puzzle starts a normal match with cards off and the puzzle FEN. The player
colour is the side to move in the FEN. A win marks the puzzle solved.

---

## 9. Replay and PGN

`src/replay.lua` stores a flat list of entries:

- a move (colour, move number, piece, from, to, capture, promotion)
- a card use (colour, name)
- a draw pick (colour, card id)

`Replay.san` writes the short chess name from the entry alone: piece letter,
capture mark, target square, promotion. Castling is found from the king move
of two files. `Replay.toPgn` writes the seven PGN headers and wraps the move
text at 78 characters. Cards become `{comments}`.

The replay does not rebuild the board. It is a record, not a second engine.

---

## 10. Settings and saves

`src/settings.lua` holds every option and a check for each value. A bad value
in an old save file is ignored, and the default is used.

The UI writes plain Lua tables with a small dump function in `src/ui/app.lua`.
`Profile.toData` and `Settings.toData` return plain tables, so the same loader
works for both. A save file is a chunk that returns one table. The loader runs
it with `pcall`.

The mid-game save is `Match.toData`, plus the menu level and mode. The loader
rebuilds the match with `Match.fromData`. Old saves get any missing effect
field from a fresh effect table.

---

## 11. The screen router

`src/ui/app.lua` has one `state` table and one `screen` string.

```
menu -> play
menu -> profile | settings | achievements | codex | campaign
     -> puzzles | tutorial | load
play -> replay (after a result, with V)
every screen -> menu (Esc or BACK)
```

Each screen draws itself and adds its clickable boxes to a list in
`src/ui/screens.lua`. `Screens.hit(x, y)` returns the box under the mouse.
This keeps input code in one place and drawing code out of `app.lua`.

The play screen has two columns. `Board.frame(w, h)` returns the board box
and the side box, and both `board.lua` and `hand.lua` read it. The board is
on the left, the status and the three hand cards are on the right, so a card
click and a board click can never share a point. A window narrower than 640
pixels still gets a 320 pixel board.

All colours and fonts come from `src/ui/theme.lua`. Brass is the only bright
colour, and `widgets.lua` gives it to the main action of a screen. Every other
button is a plain panel with a thin line.

The play screen is the only screen that changes the match. It calls:

- `Match.playMove` for a chess move
- `Match.useCard` for a card
- `Match.pickDraft` for a draw

After each change it records the entry, plays a sound and calls
`finishIfOver`. That function runs once per game and updates the profile,
campaign, puzzles and achievements.

---

## 12. Tests

The tests are plain Lua scripts with a small `ok(name, condition)` helper.

`run_chess.lua` checks the rules: moves, castling, en passant, promotion,
king capture, the draw clock and FEN parsing.

`run_cards.lua` checks the draw flow, the illegal-move refusal, every card
effect, the effect timers, the save format and the bot card use.

`run_core.lua` checks the new systems: settings checks, Elo maths, XP levels,
achievement unlocking, PGN text, campaign progress, every puzzle answer, the
new card effects and the hint.

A test that fails stops with exit code 1, so a build script can see it.

---

## 13. Browser notes

Cupid runs the game with love.js. That build has three limits to respect:

1. Lua 5.1 only. No `goto`, no integer division, no `bit` library.
2. No window control. `conf.lua` sets a size; the browser shows a canvas.
   Keep the settings simple.
3. Audio needs a click. Browsers block sound before the first user
   action.

The code avoids threads, sockets and shaders, so it runs on the plain
single-file player.

---

## 14. Where to add a feature

| I want to add... | Change these files |
| --- | --- |
| a new card | `src/cards.lua`, then a test in `test/run_cards.lua` |
| a new screen | `src/ui/screens.lua`, plus a branch in `src/ui/app.lua` |
| a new bot level | `src/bot.lua` (`Bot.LEVELS`) and the menu list |
| a new puzzle | `src/puzzles.lua` and one line in `run_core.lua` |
| a new achievement | `src/achievements.lua` only |
| a new campaign stage | `src/campaign.lua` only |
| a new sound | `assets/sounds/`, `src/ui/assets.lua`, `CREDITS.md` |

Keep every data-only change behind a test. The game has one big rule: the
data layer never needs a window to prove that it works.
