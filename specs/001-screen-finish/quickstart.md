# Quickstart: Screen Finish Pass

How to check this feature by hand.

## Rule checks

Run from the project root with Lua 5.1:

```sh
lua5.1 test/run_chess.lua
lua5.1 test/run_cards.lua
lua5.1 test/run_core.lua
lua5.1 test/smoke_ui.lua
```

All four suites must pass.

## Screen checks

1. Run `love .` at 1000x800.
2. Open Campaign. The header shows the won count. Stage 1 has a brass
   edge, says OPEN, and its button is brass. Later rows say LOCKED.
3. Open Puzzles. The header shows the solved count. Solve one puzzle, then
   look again: the row is green and says AGAIN.
4. Open How to play. Four marks sit under the panel, and the current page
   mark is brass.
5. Start a bot game. The top right line says "Cards: on. Next draw: move
   N".
6. Hover a button. It gets a lighter fill and a brass line.
7. Open a draw. Hover a card. It lifts 6 pixels and shows a brass edge.
8. Make a move. The piece slides to the new square in about 0.14 s. Turn
   card animations off in Settings and the piece jumps with no slide.
9. Finish a game, then press V. Last game shows the result, the move list
   with the piece letter (for example "1. Rxa8"), and no toast over the
   title.

## Result on 2026-12-13

- `run_chess` 32 passed, `run_cards` 73 passed, `run_core` 67 passed,
  `smoke_ui` 22 passed. Syntax check clean.
- Looked at in a real LÖVE 11.5 window: menu, Campaign, Puzzles, How to
  play, a puzzle game, the win state and Last game. Hover and the board
  slide were seen.
- Not checked: the Cupid/love.js build, the two-player pass screen, and
  the sound.
