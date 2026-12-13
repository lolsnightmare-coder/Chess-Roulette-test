# Chess Roulette Constitution

## Core Principles

### I. Plain Lua Data Layer
Every rule, card, bot and profile file must run in plain Lua 5.1 with no
`love.*` call. Only `src/ui/` may touch LÖVE. A change to the data layer must
be provable in the terminal.

### II. Tests Before Claims
Run the four suites before saying a change is done. Report the counts you
saw. A failing test stops the work. Never weaken a check to make it pass.

### III. CC0 Assets Only
Every picture, sound and font has a licence row in `CREDITS.md`. Hand-made or
public-domain art only. No generated art, no unknown licence.

### IV. Short Simple English
Code comments, docs and on-screen text use short sentences in simple English
(ASD-STE100 style). One idea per sentence. Active voice.

### V. Seen, Not Assumed
A screen change is unverified until a real LÖVE window shows it. Say which
screens you looked at and which you did not. Never claim a look you did not
see.

### VI. Small Files, Small Changes
Keep each file short and each change small. Do not refactor code that works.
Add no dependency the project does not already use.

## Constraints

- LÖVE 11.5 through love.js on Cupid. Lua 5.1 only. No `goto`, no `bit`,
  no integer division.
- Window is 1000x800. Every screen must fit that size.
- The save folder holds plain text files only.

## Development Workflow

1. Write the spec in `specs/<number>-<name>/spec.md`.
2. Write the plan and the tasks.
3. Implement the tasks one at a time.
4. Run the tests. Look at the screens in a real window.
5. Report what you changed, what passed and what you did not check.

## Governance

This file wins over habit. An amendment needs a note in the spec that
changes it. Keep the version line below in step.

**Version**: 1.0.0 | **Ratified**: 2026-12-13 | **Last Amended**: 2026-12-13
