# Tasks: Screen Finish Pass

**Input**: `specs/001-screen-finish/`

## Phase 1: Campaign screen

- [x] T001 [US1] Count won stages in `src/ui/screens.lua` with
  `Campaign.status`, and put the count in the header.
- [x] T002 [US1] Add the state word WON, OPEN or LOCKED to each campaign
  row. Keep the button box at x 840, w 96.
- [x] T003 [US1] Add a brass edge to the open stage row.

## Phase 2: Puzzles, tutorial and replay


- [x] T004 [US1] Put the solved count in the puzzles header.
- [x] T005 [US1] Tint a solved puzzle row and keep the `[x]` mark.
- [x] T006 [US1] Draw four page marks under the tutorial panel.

## Phase 3: Replay and play screen

- [x] T007 [US1] Show "No moves yet." in the replay panel when the game
  has no entries.
- [x] T008 [US2] Show "Next draw: move N" in the play top bar when cards
  are on and `nextDraw` is a number.

## Phase 4: Board letters

- [x] T009 [US3] Draw board letters in the opposite palette colour of the
  square.

## Phase 4b: Moving parts

- [x] T015 [US4] Light a button under the mouse in `src/ui/widgets.lua`.
- [x] T016 [US4] Lift a draft card under the mouse in `src/ui/hand.lua`.
- [x] T017 [US4] Slide a moved piece across the board in `src/ui/board.lua`
  and `src/ui/app.lua`, behind the card animation setting.
- [x] T018 [US4] Keep toasts off the side screens in `src/ui/app.lua`.
- [x] T019 [US4] Look at a hover and at a move in a real window.

## Phase 5: Check

- [x] T010 Run `run_chess.lua`, `run_cards.lua`, `run_core.lua` and
  `smoke_ui.lua`. Report the counts.
- [x] T011 Run the syntax check on every Lua file.
- [x] T012 Take screenshots of Campaign, Puzzles, How to play and the play
  screen in a real LÖVE 11.5 window at 1000x800.
- [x] T013 Compare the piece colours at 1x on the Walnut theme.
- [x] T014 Write the check result in `quickstart.md` and the final report.
