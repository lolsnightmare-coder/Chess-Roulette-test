# Card Info and Match Info Implementation Plan

> **For agentic workers:** Use the executing-plans approach: do each task in
> order, write the test first, and run the test after the code.

**Goal:** Show the bot hand when it is open, fix the status line, show live
match info, and cover the draw offer, Peek and effect text with tests.

**Architecture:** `src/match.lua` gains a pure `Match.effectsText` helper.
`src/ui/hand.lua` gains `Hand.drawOpen` and loses the unused `tall` flag.
`src/ui/app.lua` reorders the status line and draws the effects, material lead
and last card. `test/run_cards.lua` gets the new tests.

**Tech Stack:** Lua 5.1 / LÖVE 11.4. Headless tests with a fake `love` table.

**Spec:** `docs/superpowers/specs/2026-12-19-card-info-and-competition-design.md`

## Global Constraints

- No `love.*` calls in `src/match.lua` or `src/cards.lua`.
- No new game files in `chess-roulette.love`.
- Plain Lua 5.1 only. No `goto`, no `bit`.
- Keep the 1000x800 side panel layout.
- No test files inside the `.love` packages.

## Review Focus

- Peek from the player must show the bot hand, not the player hand.
- Peek from the bot must show the "Your hand is open to the bot." note, not
  the bot hand.
- Both hands open together must read "Both hands are open."
- A finished game must show the result text even when a hand is still open.
- A draw offer must never show the same card twice.

---

### Task 1: Draw offer, Peek and effect text tests

**Files:**
- Modify: `test/run_cards.lua`
- Modify: `src/match.lua`

**Interfaces:**
- Produces: `Match.effectsText(m, colour) -> string`, a comma-separated list
  of active effects for that side, or `""`.

- [ ] Add tests in `test/run_cards.lua`: an offer holds 3 different cards from
  the current tier or lower; over 200 seeds the first two cards can be two
  abilities, two curses, or one of each; Peek sets `openBook = 3` on the other
  side, leaves the own `openBook` at 0, and keeps the turn; `Match.effectsText`
  returns `"hand open 3"`, `"frozen e5 3"`, `"shield e1 3"`, and `""`.
- [ ] Run `lua5.1 test/run_cards.lua`. The new tests fail on the missing
  `Match.effectsText`.
- [ ] Add `Match.effectsText` and its local helper in `src/match.lua`. List
  fixed-order flags first, then frozen and shielded squares in square order.
- [ ] Run `lua5.1 test/run_cards.lua`. All tests pass.

### Task 2: Side panel info

**Files:**
- Modify: `src/ui/hand.lua`
- Modify: `src/ui/app.lua`

**Interfaces:**
- Produces: `Hand.drawOpen(m, viewerColour)` which draws the other side's hand
  when its `openBook` is on.
- Uses: `Match.effectsText`, `Cards.byId`, `Bot.VALUE`.

- [ ] `hand.lua`: remove the `tall` parameter from `drawCardFace`. Add
  `Hand.drawOpen` with compact cards (name, type and tier) below the player
  hand. Show a "No cards." line for an empty hand.
- [ ] `app.lua`: in `statusLine`, return the result and turn text first. Add
  `openHandNote(m)` for the second line. Draw the note on its own line in the
  status panel.
- [ ] `app.lua`: draw "You: ..." and "Bot: ..." effect lines when active, and
  one line with the material lead and the last card played. Call
  `Hand.drawOpen` in `drawPlay`.
- [ ] Run `lua5.1 test/smoke_ui.lua` and `lua5.1 test/all.lua`. All pass.

### Task 3: Docs and package

**Files:**
- Modify: `BOT-LESSONS.md`, `README.md`, `CODING-ORDER.md`

- [ ] Move section 8 before section 9 in `BOT-LESSONS.md`. Rewrite section 10
  as the current draw, Peek and hand rules, not a change log.
- [ ] Update the test counts, the side panel notes, and the file line counts.
- [ ] Run `sh build.sh` and `unzip -t chess-roulette.love`.
- [ ] Check that the package has no test files and that the source checksums
  match.
