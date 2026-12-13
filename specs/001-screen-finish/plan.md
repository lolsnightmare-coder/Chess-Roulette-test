# Implementation Plan: Screen Finish Pass

**Branch**: `001-screen-finish` | **Date**: 2026-12-13 | **Spec**: [spec.md](./spec.md)

## Summary

Bring the four unchecked screens (Campaign, Puzzles, How to play, Last
game) into the same design as the menu and the play screen. Add the card
clock to the play screen. Fix the board letter colour, which has low
contrast on dark squares. Then look at the screens in a real LÖVE window.

No data file changes. No new assets. No new dependency.

## Technical Context

**Language/Version**: Lua 5.1 (LuaJIT through LÖVE 11.5)

**Primary Dependencies**: LÖVE 11.5 only

**Storage**: plain Lua tables in the LÖVE save folder

**Testing**: `test/run_chess.lua`, `test/run_cards.lua`,
`test/run_core.lua`, `test/smoke_ui.lua` with Lua 5.1

**Target Platform**: desktop window 1000x800, and the web through love.js

**Project Type**: single project, 2D game

**Performance Goals**: 60 frames per second; the change only draws text

**Constraints**: data files stay free of `love.*`; Lua 5.1 only; keep files
short

**Scale/Scope**: two UI files, about 80 changed lines

## Constitution Check

| Rule | Check |
| --- | --- |
| I. Plain Lua data layer | PASS. Only `src/ui/` changes. |
| II. Tests before claims | PASS. Four suites run after the edit. |
| III. CC0 assets only | PASS. No new asset. |
| IV. Short simple English | PASS. New on-screen text is short. |
| V. Seen, not assumed | PASS. Four screenshots from a real window. |
| VI. Small files, small changes | PASS. No refactor. |

## Project Structure

### Documentation (this feature)

```text
specs/001-screen-finish/
├── spec.md
├── plan.md
├── tasks.md
└── quickstart.md
```

### Source Code

```text
src/ui/screens.lua     campaign, puzzles, tutorial marks, replay empty state
src/ui/app.lua         card clock line on the play screen
src/ui/board.lua       board letter colour per square
test/smoke_ui.lua      unchanged; must still pass
```

**Structure Decision**: the work stays inside the existing UI layer. Every
screen already lives in `screens.lua`, and the play top bar lives in
`app.lua`.

## Phase 0: Research

- The header helper `header(title, subtitle)` already takes a second line.
  Progress counts go there, so no new layout is needed.
- `Campaign.best(p)` counts the longest run of wins from stage 1, not the
  number of stages won. The screen counts won flags itself with
  `Campaign.status`.
- `Puzzles.solvedCount(p)` already exists. It is used on the menu.
- `Match` stores `nextDraw`. An old save can lack it, so the play screen
  checks the type.
- `smoke_ui.lua` clicks Campaign at (888, 113) and Puzzles at (870, 123).
  The row height and the button box must not move.
- The board letters use `Theme.faint` on every square. On a dark square the
  contrast is poor. The palette itself gives a readable pair: dark text on
  the light square and light text on the dark square.

## Phase 1: Design

- **Campaign row**: number, name, text, Elo, state word, button. The open
  stage gets a brass edge on the left. The state word is WON, OPEN or
  LOCKED, so the screen does not rely on colour alone.
- **Puzzle row**: a won row uses the same green tint as a won stage, and
  the name keeps the `[x]` mark.
- **Tutorial**: four marks under the panel show the page. The current mark
  is brass.
- **Replay**: an empty game shows one sentence in the panel.
- **Play top bar**: right side reads "Cards: on. Next draw: move N" when
  the value is a number.
- **Board letters**: use the opposite palette colour of the square.

## Complexity Tracking

No violation. No new file, no new state, no new asset.
