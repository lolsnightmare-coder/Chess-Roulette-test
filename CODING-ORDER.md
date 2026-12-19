# Chess Roulette: coding order

This document gives the order to write the files. Write a file only after the
files below it in the list exist. Each file uses the files that come before it.

The game is plain LÖVE Lua. There is no JavaScript. `assets.love` holds the art,
the sounds and the font.

## Done

These files are complete:

| File | Lines | What it does |
| --- | --- | --- |
| `conf.lua` | 8 | Window title, size and save folder. |
| `src/chess.lua` | 395 | The chess rules. Moves, checks, mate, FEN. |
| `main.lua` | 96 | LÖVE callbacks. Mounts `assets.love`. Sends taps to the app. |
| `assets.love` | art | Pictures, sounds and font. Built from `assets/`. |

Do not change these files to start a new file. Write the new file so that it
fits the functions these files call.

## Stage 1: saved data (no other game file)

Start here. These two files have no `require` line.

1. `src/settings.lua` (84 lines). Volume, theme, animations, hints. Checks a
   value before it saves it.
2. `src/profile.lua` (196 lines). Rating, win record, XP, level and saved flags.

Check: `lua5.1 test/run_core.lua` loads both files.

## Stage 2: game content

These files use `src/chess.lua` and the Stage 1 files only.

3. `src/cards.lua` (885 lines). The card list, the rarities, the curse cards and
   the card effects. This is the largest file. Write it after the rules.
4. `src/match.lua` (378 lines). One game: board, hands, clock, card draws. It
   needs `chess.lua` and `cards.lua`.
5. `src/openings.lua` (216 lines). The opening book. It needs `chess.lua`.
   It picks a book move by board position.
6. `src/bot.lua` (1699 lines). The computer player for 600 to 2000 Elo. It looks
   at `match.lua`, `cards.lua` and `openings.lua`. It scores positions with
   piece squares, pawn structure, rook files, the 7th rank, king pressure on
   the enemy king and a tapered king score, then searches with a transposition
   table, alpha-beta, quiescence, a king-attack extension, null move pruning,
   late move reductions, futility pruning and principal variation search. One
   card-aware score is shared by the board score, move search, card search,
   draft and hint. The score includes card effects and hands, and the search
   keeps the transposition table on with active effects. `Bot.act` scores each
   card and each move with the same search look, then uses the best one. It
   never plays a curse. `Bot.chooseDraft` tries each offered card with the same
   score and search, so a weak card can beat a strong one. A curse never beats
   an ability in a draw. The card search deep-scores the best pick of every
   card in the hand, so one card cannot crowd out another card.
7. `src/hint.lua` (28 lines). A hint for the player. It needs `match.lua` and
   `bot.lua`.

Content files that add no new game logic:

7. `src/achievements.lua` (131 lines). Unlocks one time and gives XP.
8. `src/campaign.lua` (85 lines). Eight games against stronger bots.
9. `src/puzzles.lua` (109 lines). Six mate-in-one puzzles with a FEN and a fix.
10. `src/replay.lua` (140 lines). Saves a game as a PGN file.

Check: `lua5.1 test/run_chess.lua` and `lua5.1 test/run_cards.lua`. Add the new
files to `test/run_core.lua` as you go. `lua5.1 test/train_bot.lua` trains the
bot weights with self-play games. `luajit test/train_selfplay.lua run 2` plays
5000 card-enabled self-play games and audits the bot for mistakes.

## Stage 3: screen basics

Write these three files before any screen. Every screen uses them.

11. `src/ui/theme.lua` (98 lines). Colours, board palettes and fonts.
12. `src/ui/widgets.lua` (93 lines). Button, panel, slider. It uses `theme.lua`.
13. `src/ui/assets.lua` (60 lines). Loads the pictures and the sounds from
    `assets/`.

## Stage 4: the screens

14. `src/ui/board.lua` (160 lines). Draws the board, the pieces and the marks.
    It uses `theme.lua` and `assets.lua`.
15. `src/ui/hand.lua` (183 lines). Draws the hand of cards and the open enemy
    hand. It uses
    `cards.lua`, `theme.lua`, `widgets.lua` and `board.lua`.
16. `src/ui/menu.lua` (122 lines). The title screen. It uses `profile.lua`,
    `achievements.lua`, `puzzles.lua` and `campaign.lua`.
17. `src/ui/screens.lua` (448 lines). Codex, settings, campaign, puzzles, replay
    and the end screen. It uses `widgets.lua` and the Stage 2 files.

## Stage 5: the app

18. `src/ui/app.lua` (967 lines). The screen router. It holds the game state and
    connects every file above. `main.lua` calls it. Write this file last,
    because it needs all the other files.

Check after Stage 5: start the game. The menu must show, Play must start a bot
game, and a card draw must show.

## Stage 6: tests and build

19. `test/run_chess.lua` (118 lines). Tests the rules.
20. `test/run_cards.lua` (693 lines). Tests cards, match and bot.
    `test/train_selfplay.lua` (669 lines). 5000-game self-play training and
    mistake audit for the bot.
21. `test/run_core.lua` (224 lines). Tests profile, settings, achievements,
    campaign, puzzles and replay.
22. `test/smoke_ui.lua` (177 lines). Starts the app with a fake `love` table.
23. `test/all.lua` (8 lines). Runs the four files above.
24. `build.sh`. Makes `assets.love`, then `chess-roulette.love`.

Check: `lua5.1 test/all.lua`, then `sh build.sh`.

## The rule in one line

Write a file only when every file that it needs already works. That is the
order: data, then content, then theme and widgets, then screens, then the app,
then the tests.
