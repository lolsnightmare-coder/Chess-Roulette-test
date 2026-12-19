# Card info and match info on screen

## Why

The last change made Peek open the other hand, but the player cannot see the
bot hand on screen. The status line also hides the result text while a hand is
open. Players cannot see active card effects, who leads in material, or the
last card played.

## What changes

- Show the bot hand in the side panel while its open-hand timer runs.
- Put the result text first in the status panel. Show the open-hand note on
  its own line below it. Say "Both hands are open." when both hands are open.
- Show active effects for both sides with turns left.
- Show the material lead and the last card played.
- Draw the card type line always. Remove the always-true `tall` parameter.
- Add tests for the draw offer, for Peek, and for the effect text.

## Approaches

1. Fix the gaps and add match info to the side panel (picked).
2. Fix the gaps, then change the bot to use the player hand it sees.
   Rejected: larger bot change, needs its own design and training run.
3. Fix the gaps, then write a plan for a larger change. Rejected: the fix is
   small and can be done now.

## Constraints

- Plain Lua 5.1 and LÖVE 11. No new files in the game package.
- No `love.*` calls in `src/match.lua` or `src/cards.lua`.
- Keep the 1000x800 layout. No new screens.
- Tests run headless with a fake `love` table.

## Out of scope

- Bot strength changes.
- New cards, modes or saves.
- Screens beyond the play screen.
