# Chess Roulette

Chess Roulette is chess with hidden cards. You win by taking the enemy king.
There is no check and no checkmate. If a piece can take the king, the game ends.

The game is single player. You play against a bot with five Elo levels, and
there is no network code. It has a card system with 53 cards, a campaign, six
puzzles, achievements, a profile with a rating, a replay with PGN export,
themes and a settings screen. Everything runs locally on your machine.

The code is split into small files. All the game logic is plain Lua, so the
tests run without LÖVE. The pictures and sounds are CC0. See `CREDITS.md`.

---

## 1. Install and run

You need LÖVE 11.4 or 11.5.

Run the folder:

```
love .
```

Or make one file and run that file:

```
sh build.sh
love chess-roulette.love
```

The game ships as two kinds of file: the `.lua` source files you can read and
change, and one `chess-roulette.love` file that holds all of them.

The `.love` file also holds every picture, sound and font. LÖVE reads them from
inside the package, so the game runs as one file.

To run the tests you need Lua 5.1 (or LuaJIT):

```
lua5.1 test/all.lua
```

That one file runs all four test files. You can also run one of them:

```
lua5.1 test/run_chess.lua
lua5.1 test/run_cards.lua
lua5.1 test/run_core.lua
lua5.1 test/smoke_ui.lua
```

---

## 2. How to play

1. Click one of your pieces.
2. Small dots show the squares it can move to.
3. Click a dot to move.

White moves first. The game ends when a king is taken. The game is a draw at
move 200.

### Controls

| Key | What it does |
| --- | --- |
| Mouse | Pick pieces, cards and buttons |
| R | Restart the same game |
| Esc | Cancel a card, or go back to the menu |
| S | Save the game |
| L | Load the game |
| H | Ask for a hint (the square lights up blue) |
| P | Write the last game to `last_game.pgn` |
| V | Show the replay after a game |
| Wheel | Turn the codex pages |
| F11 | Fullscreen on and off |
| F12 | Save a screenshot (`screen1.png` in the save folder) |

When the window loses focus, the game pauses. Click the window to go on.

---

## 3. The cards

Every player has a hand of up to three cards. A card is an ability (green)
or a curse (red).

- The first draw is free at move 10.
- After that, you draw every five full moves.
- A draw shows three cards. You keep one and lose the other two.
- A card costs your turn, unless the card says free.
- A full hand (three cards) gets no new draw.

Card tiers open as the game goes on:

| Tier | First move |
| --- | --- |
| 1 | move 6 |
| 2 | move 20 |
| 3 | move 32 |

The draw shows two cards that can be both abilities, both curses, or one
ability and one curse. The third card is always a random card. Curses can
hurt you. You may still pick one for a surprise.

Peek opens the other hand for three turns. While the bot hand is open, the
side panel shows the bot cards below your hand. The side panel also shows the
active effects for both sides, the material lead and the last card played.

Open the CARD CODEX screen on the title screen to read all 135 cards.

---

## 4. Game modes

### Bot game
Pick a level: 600, 900, 1200, 1600 or 2000 Elo. The bot opens with an opening
book of 108 main lines, so it plays normal openings such as the Italian, the
Ruy Lopez, the Sicilian and the Queen's Gambit. It scores positions with piece
squares, pawn structure, rook files, the 7th rank, the bishop pair, king
safety and pressure on the enemy king. The king score blends from midgame to
endgame as pieces leave the board. It searches deeper at higher levels and
uses ideas from Stockfish: a transposition table, null move pruning, late
move reductions, futility pruning and principal variation search. A king
under attack adds one more ply at the leaf, so the search sees king threats.
The capture search looks 7 plies deep, so short tactics and sacrifices are seen.
Strong levels search up to five plies deep, more than the old bot, and keep
the search fast. Low levels pick from a small pool of near-best moves. No
level picks a random move.

The bot uses one card-aware score for the whole game. The board score, move
search, card search, draft and hint all call the same score. The score includes
cards in hand and card effects. Frozen, shielded and spy values follow the
piece on the board, so they stay correct at every search leaf. The search
keeps the transposition table on while a card effect is active. It also
orders moves that use a card effect, such as a move with the Spy piece.

Before it moves, the bot scores every card in its hand and every legal move
with the same search look. A weak card can beat a strong card when its effect
is better for this board. In a draw, the bot tries each offered card and keeps
the one with the best future score, so a useful low-tier card can beat a strong
card with no target. A card costs the turn, so the bot uses an ability only
when the result is clearly better than its best move. In the opening it keeps
its move unless a card is much better. A free card costs nothing, so it uses
one when the position gets better. The card search follows card effects such
as frozen pieces, shields and a safe king, so it sees when a card is needed to
save the king. A curse hurts the bot, so it does not play one. The bot never
reads your hand while it is closed. When the bot plays Peek, it reads your
hand while the open-hand timer runs. You are always White and move first.

The bot deep-scores the best square pick of every card in its hand, so one
card cannot hide another card. In a draw it never picks a curse over an
ability. `test/train_bot.lua` trains the positional weights with self-play
games. `test/train_selfplay.lua` runs 5000 card-enabled self-play games and
audits the bot for mistakes. The self-play games give both sides the free
first draw in the first round, as a normal game does. `BOT-LESSONS.md` records
the test results, the
learned weights and the mistakes.

The bot has seven levels: 600, 900, 1200, 1600, 2000, 2400 and 2800 Elo.

### Campaign
Twenty-four stages, from 600 to 2800 Elo. Win a stage to open the next one.
Cards start at stage 3. Each first win gives XP. The list has three pages.

### Puzzles
6030 one-move puzzles: 30 hand-made ones and 30 packs of 200 checked
positions (files `src/puzzles/packNN.lua`). The goal is to take the enemy
king. The puzzles show a hint. A solved puzzle stays solved in your profile.
The list pages seven puzzles at a time.

### Daily, seed and gauntlet
Daily uses today's date as the seed. Seed run counts up from 1000. Two games
with the same seed offer the same cards. The daily result is saved in the
profile. Gauntlet is one run through all seven bot levels: a win moves up a
level and a loss sends you back to the first level.

`tools/gen_puzzles.lua` makes the puzzle packs. It checks that every puzzle
has exactly one legal move that takes the king.

---

## 5. Profile and progress

The game keeps a profile in the save folder (`profile.lua`).

- Rating: starts at 1200. A win moves it up, a loss moves it down. New
  players move faster (K = 40). The rating has a floor of 100.
- XP and titles: each game gives XP. Wins, fast wins, clean wins and
  curses add more. Titles: Beginner, Learner, Club Player, Tactician,
  Strategist, Expert, Master, Grandmaster.
- Achievements: 65 goals, from the first game to 1000 games and 2000 cards
  used. Each achievement gives 25 XP.
- Totals: games, wins, losses, draws, win streak, moves, cards, kings.

The profile screen shows all of it.

---

## 6. Other screens

- SETTINGS: sound volume, music volume, all sounds, button clicks, card
  animation, move dots, board letters, auto-save, fast bot moves, animation
  speed (Slow, Normal, Fast, Instant), six piece styles and sixteen board
  themes.
- ACHIEVEMENTS: all 65 goals with a tick when done.
- CARD CODEX: every card, its tier and its text, seven pages. Five rooms:
  All, Abilities, Curses, Free and Tier 3.
- HOW TO PLAY: fourteen short pages about the rules and the controls.
- STATS: games by mode, cards by type, card tiers, wins by colour, the
  fastest win and the recent game list.
- CARD COLLECTION: every card you have seen or picked in a draw.
- REPLAYS: the last ten games, with a viewer, move counts and PGN tools.
  The PGN screen shows the PGN text and can save it or copy it.
- DAILY and SEED RUN: a fixed seed gives the same draws.
- GAUNTLET: beat all seven bot levels in one run.
- LAST GAME: the replay after a game, with move and capture counts and the
  PGN screen. `Replay.fromPgn` reads a PGN text back into a replay.

---

## 7. Files

```
main.lua                 LÖVE callbacks only and touch input
conf.lua                 window and title
build.sh                 makes assets.love and chess-roulette.love
assets.love              the pictures, sounds and font
chess-roulette.love      all game files in one package
assets/pieces/           the piece strip pictures
assets/fonts/            the title font and its licence
assets/sounds/           move, capture, click, card and shuffle sounds
src/chess.lua            the chess rules and the board
src/cards.lua            the base cards, target kinds and the draw
src/match.lua            one match: hands, effects, draws, clock, save
src/bot.lua              the bot: levels, evaluation, search, card use
src/openings.lua         the opening book of 108 main lines
src/profile.lua          rating, XP, titles, totals
src/achievements.lua     the 65 goals
src/settings.lua         checked settings
src/campaign.lua         the twenty-four stages
src/puzzles.lua          the base puzzles and the pack loader
src/puzzles/pack01..30   the generated puzzle packs (200 each)
src/cards_more.lua       the second pack: 40 cards
src/cards_pack3.lua      the third pack: 42 cards with new rules
src/modes.lua            daily, seed and gauntlet mode rules
src/replay.lua           move list, PGN writer, reader and stats
src/hint.lua             one good move for the player
src/ui/theme.lua         colours, board themes, fonts
src/ui/widgets.lua       small drawing helpers
src/ui/assets.lua        loads pictures and sounds
src/ui/board.lua         draws the board and finds squares
src/ui/hand.lua          the hand, the open enemy hand and the draw picker
src/ui/menu.lua          the title screen
src/ui/screens.lua       profile, settings, achievements, codex, campaign,
                         puzzles, tutorial and replay screens
src/ui/app.lua           screen router, input, bot turns, results
test/run_chess.lua       chess rules tests
test/run_cards.lua       card, match and bot tests (121 tests)
test/run_cards_more.lua  tests for the 40 extra cards (54 tests)
test/run_cards_pack3.lua tests for the third pack and new rules (73 tests)
test/train_bot.lua       self-play training for the bot weights
test/train_selfplay.lua  5000-game self-play training and mistake audit
test/run_core.lua        profile, settings, achievement, replay, campaign,
                         puzzle, new card and hint tests
test/run_growth.lua      bot level, opening, campaign, puzzle and goal tests
test/all.lua             runs all test files
test/smoke_ui.lua        draws every screen with a fake love table
CREDITS.md               the CC0 asset sources
BOT-LESSONS.md           bot tests, merge, training results and mistakes
```

---

## 8. How a turn works

1. `App` gets the click and finds the square with `Board.squareAt`.
2. `Match.playMove` checks the move against `Match.legalMoves`. A bad move is
   refused and the state does not change.
3. The move is applied with `Chess.applyMove`.
4. `Match.finishTurn` ticks the effects, applies a skip, and opens a draw at
   the right move number.
5. `App` records the move in the replay and checks the result.
6. On a result, `App` updates the profile, the campaign, the puzzles and the
   achievements one time.

A card uses the same path: `Match.useCard` copies the match, checks the
targets with `Cards.checkTargets`, runs the card effect, removes the card and
passes the turn unless the card is free.

---

## 9. Save files

The game writes four files in the LÖVE save folder:

| File | What is inside |
| --- | --- |
| `profile.lua` | rating, XP, totals, flags, puzzles, achievements |
| `settings.lua` | volume, theme, piece style, speed and the option switches |
| `savegame.lua` | a match in the middle of a game |
| `last_game.pgn` | the last game as PGN |
| `replay.pgn` | a replay saved from the PGN screen |

All files are plain text. `profile.lua` and `settings.lua` are Lua tables, so
a person can read and edit them.

---

## 10. Tests

| Test file | Checks |
| --- | --- |
| `run_chess.lua` | 32 chess rule tests |
| `run_cards.lua` | 121 card, match, save, opening and bot tests |
| `run_core.lua` | 107 profile, settings, achievement, replay, PGN, campaign, puzzle, card and hint tests |
| `smoke_ui.lua` | 42 screen and click tests with a fake LÖVE table |

The tests use plain Lua 5.1. They do not need LÖVE, a window or a sound card.

---

## 11. Build time

A rough estimate for one beginner who writes this by hand, with learning and
debugging:

| Part | Hours |
| --- | --- |
| Chess rules and tests | 14 |
| Cards: data, effects, targets, tests | 12 |
| Match state, effects, clock, save | 8 |
| Bot: search, levels, card use | 11 |
| Opening book | 2.5 |
| UI: board, hand, menu, screens | 16 |
| Profile, achievements, settings | 4.5 |
| Campaign, puzzles, replay, hints | 6 |
| Test runner, trainer, fake LÖVE tests | 7 |
| main.lua, conf.lua, build script | 1.5 |
| Docs | 2 |
| Assets, credits, polish | 4.5 |
| Total | 89 |

The real time depends on the person. A first game with this many systems is
not a weekend job.

---

## 12. Cupid and the .love package

Cupid (cupid.hackclub.com) is a web page that edits and runs a Lua game.
The game is plain Lua and LÖVE 11.5. No JavaScript is needed or used.

To put the game on Cupid, the project holds two kinds of file:

- `.lua` files for all the code: `main.lua`, `conf.lua` and `src/`.
- `assets.love` for the pictures, the sounds and the font.

`main.lua` reads `assets.love` at start and mounts it. After that the code finds
`assets/pieces/w.png` as usual. If the mount does not work, the game still finds
the loose `assets/` folder. So keep both in the project, or only `assets.love`
in the editor and `assets/` on your machine.

A few rules keep the game safe in that editor:

- All sounds load as `static`. A short sound plays at once, with no stream.
- There are no threads. The code never uses `love.thread`.
- The bot cuts its search to three moves deep when LuaJIT is absent, so a
  slow machine still answers fast at the 2000 Elo level. The transposition
  table also turns itself off when the Lua `bit` library is absent.
- A tap can send a touch event and a mouse event. `main.lua` uses one of them.
- Sound starts after the first click on the game screen. This is a web rule.
- Saves stay in the storage of each player.
- `conf.lua` sets the window size. Set it there, not later in the game.

For the `.love` package:

- `main.lua` and `conf.lua` must stay in the top folder. LÖVE reads them first.
- `build.sh` zips the game into `chess-roulette.love`. Run it after a change.
- Keep the window at 1000x800. Many phones and tablets have a smaller screen.
- Touch input works: a tap acts as a click.
- Do not use LÖVE 12 functions.
- Do not use `goto` or `bit`. The code must run as Lua 5.1.
- The save folder is per game (`chess-roulette`).

---

## 13. Bot improvement tasks

- Done: the same-depth search is faster in plain chess at depth 4. The new bot takes 6.15 s per game and the old bot takes 8.22 s per game. In card games at depth 4 the new bot takes 6.12 s per game and the old bot takes 6.70 s per game.
- Done: the board score, move search, card search, draft and hint share one card-aware score.
- Done: the TT stays on with card effects, and static card terms are computed once per search.
- Done: same-depth tests against the old bot gave the new bot 57.1% in 84 games. Depth 3 with cards: 57.1%. Depth 4 with cards: 60.7%. Depth 4 plain chess: 53.6%.
- Done: the old bot and the new bot are merged. Every card in the hand gets a deep look, and a curse never beats an ability in a draw.
- Done: 5000 self-play games on InstaBox tuned the weights and found the mistakes in `BOT-LESSONS.md`.
- Done: the bot ran on InstaBox and the game is recorded.
- Add more tactical tests for combos, sacrifices and forced king attacks.
- Add a time limit to deep searches so slow machines stay fast.
- Done: self-play tested the new king safety weights. `kingOpen` stays at -12 and `kingAttack` stays at 2.

---

## 14. Licence

The game code is free to use and change. The art and sound files are CC0.
See `CREDITS.md` for the sources.
