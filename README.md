# Chess Roulette

Chess Roulette is normal chess with hidden cards. You win by taking the
enemy king. No check. No checkmate. Every 5 full moves, each player gets a
card draw: 3 cards, pick 1. A card can break the normal chess rules.

This is a LÖVE 11.5 game. It is written in Lua.

## Run the game

1. Install LÖVE 11.5 from https://love2d.org.
2. Open a terminal in this folder.
3. Run `love .`

You play White. The bot plays Black. Pick a bot level on the title screen.

Controls:

- Left click a piece, then left click a marked square. The small dots are
  legal moves.
- Left click a card in your hand to use it. Gold squares are valid targets.
  Click the target squares. Escape cancels nothing yet; press R to restart.
- R starts a new game. Esc quits.

## Run the tests

The rules have no `love.*` calls. They run in plain Lua 5.1:

```
lua5.1 test/run_chess.lua
lua5.1 test/run_cards.lua
```

Both scripts print PASS or FAIL for each check and exit with code 1 on a
failure.

## The files

| File | What it does |
|---|---|
| `main.lua` | Boot file. It hands every LÖVE callback to the screen code. |
| `conf.lua` | Window size, title and the modules the game needs. |
| `src/chess.lua` | The chess rules. Board, moves, castling, en passant, promotion, king capture. |
| `src/cards.lua` | The card list, card text, draw offers and card effects. |
| `src/match.lua` | One game: board, hands, curses, card clock and turn order. |
| `src/bot.lua` | The bot. 5 Elo levels. Search depth and blunder chance set the strength. |
| `src/ui/theme.lua` | Colours and fonts. |
| `src/ui/assets.lua` | Loads the piece pictures and the sounds. |
| `src/ui/board.lua` | Draws the board and turns a click into a square number. |
| `src/ui/hand.lua` | Draws your hand and the 3-card draw. |
| `src/ui/menu.lua` | Title screen: bot level, cards on or off, start. |
| `src/ui/app.lua` | Game screen: input, bot turns, card use, status text. |
| `DESIGN.md` | The design notes: rules, 37 cards, tiers, bot table, time estimate. |

## How the code works

### Squares

The board is a list of 64 squares. Square 1 is a1. Square 64 is h8. A piece
is a two-letter word: `wp` is a white pawn, `bk` is a black king. An empty
square is `nil`.

`src/chess.lua` makes moves in two ways:

- `Chess.movesFrom(state, square)` returns the moves of one piece.
- `Chess.moves(state)` returns all moves for the player whose turn it is.

`Chess.applyMove(state, move)` plays a move and returns a new state. It does
not change the old state. This is easy to test.

`Chess.apply(state, move)` checks the move first. If the move is illegal it
returns `nil` and a message, and the state does not change. The screen uses
this function, so a wrong click can never break the board. The tests check
this.

### Cards

`src/cards.lua` holds a list. Each card has an id, a name, a type (ability
or curse), a tier, a short text, a list of targets and an `apply` function.

A target is a rule for one click: `ownNonKing` means "one of your pieces,
not the king". `empty` means "an empty square". The screen asks the card for
the valid squares with `Cards.targetSquares`. Then it sends the clicks to
`Match.useCard`. That function checks the targets again, then calls the card
function. The card changes the board, a timer, or the hand.

A card that is not marked `free` ends your turn. A free card, like Revive,
lets you move after it.

The draw is `Cards.offer(tier)`. It takes 1 ability, 1 curse and 1 random
card, then mixes the 3. The hand holds 3 cards at most. A full hand gets no
draw.

### One game

`src/match.lua` holds the match:

- `chess` is the board.
- `hands` are the cards of each player.
- `effects` are timers: silence, frozen squares, cursed next move.
- `lost` holds pieces that were taken. Revive uses it.
- `pending` is the open draw. No move is allowed while a draw is open.
- `queue` holds the draws that are still to come.

`Match.playMove` looks for the move in `Match.legalMoves`. That list already
removes frozen pieces and moves that a curse blocks. If the move is not in
the list, the function refuses it with "Illegal move." and the game keeps
its state. This is the corrupt-board fix.

`Match.useCard` checks the turn, the silence timer and the card targets.

`Match.finishTurn` clears a "next move" curse, counts down the timers, and
opens a new draw every 5 full moves, starting at move 10.

### The bot

`src/bot.lua` uses a small alpha-beta search. It scores a position by
material. It looks 1 to 4 moves ahead, by level. The level also sets the
blunder chance: a weak bot picks a random legal move more often.

The bot always takes a free king, because that wins at once.

The bot only sees `Match.legalMoves` for its first move. It does not read
your hand. This follows the design rule: no hidden information for the bot.

## What works in this build

- Full chess rules, with king capture instead of checkmate.
- Illegal moves are refused. The board never changes on a bad move.
- 5 bot levels: 600, 900, 1200, 1600 and 2000 Elo.
- Card draws, hand of 3 cards, tier 1 cards, 11 of them:
  Revive, Swap, Trade, Castle Rush, Sidestep, Reinforce, Silence, Anchored,
  Heavy Hands, Crossed Wires, Narrow.
- Cards can be turned off on the title screen.
- Sounds and pictures from CC0 sources.

## What is not coded yet

- Tier 2 and tier 3 cards are in the card list but not offered. The screen
  says "This card is not ready in this build." if one is found.
- The bot drafts cards but does not use them.
- Two players on one screen.
- Save and load.
- Card animation and a card-free flag on the board screen.

## Credits

See `CREDITS.md`. All art and sound files are CC0.
