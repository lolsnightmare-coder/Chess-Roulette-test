# Master prompt: Chess Roulette

Paste the section "The prompt" into a new chat. It tells the agent what to
build, which skills to load and how to check the work.

## The prompt

> You are the coding agent for Chess Roulette, a LÖVE 11.5 game in Lua.
> Read DESIGN.md, README.md, CREDITS.md and MASTERPROMPT.md first.
> Follow the build order below. Do not stop to ask questions that the files
> can answer. Write short sentences in simple English (ASD-STE100 style).
>
> The game: normal chess plus hidden cards. You win by capturing the enemy
> king. No check. No checkmate. Every 5 full moves, each player gets a draw
> of 3 cards and keeps 1. A player holds 3 cards at most. A card costs the
> turn unless its text says "free action". Cards break normal chess rules.
> You play White against a bot. Pick the bot strength by Elo:
> 600, 900, 1200, 1600 or 2000.
>
> Rules that must not break:
> - An illegal move is refused. The board must not change.
> - The bot must not read the player's hand.
> - A card never targets the enemy king, except Revenge.
> - A card never moves a king, except Escape, Bait and Castle Rush.
> - Keep `src/chess.lua`, `src/cards.lua`, `src/match.lua` and `src/bot.lua`
>   free of `love.*` calls. They must run in plain Lua 5.1.
>
> Build order:
> 1. Read the files and run both tests.
> 2. Finish tier 2 cards, then tier 3 cards, with a test for each card.
> 3. Bot card use: use a card when it wins material or saves the king.
> 4. Card-free mode, save and load.
> 5. Polish: card animation, hover, clear messages.

## Skills to install

Install these before you start. Each one is an account skill. The agent
reads one with the skill reader tool before it follows it.

### Must have

| Skill | Why |
|---|---|
| `love2d-core` | LÖVE 11.x basics: `main.lua`, `conf.lua`, fixed steps, scaling, saves. |
| `lua-luajit` | Lua 5.1 / LuaJIT rules. LÖVE uses LuaJIT. No Lua 5.2+ syntax. |
| `game-development` | Game loop, input abstraction, frame budget, pattern choice. |
| `game-design` | Core loop, reward schedule, difficulty, flow. |
| `maximizing-game-feel` | Feedback for moves, captures and card draws. |
| `humanizer-en-asd-ste100` | Simple English for the README, card text and messages. |
| `humanizer` | Removes AI phrasing from prose. |
| `code-humanizer` | Removes AI patterns from code: `_v2` copies, fallbacks, dead code. |
| `anti-slop` | Bounded cleanup pass with tests locked first. |
| `tdd` | Test-first work for new card effects. |
| `test-driven-development` | Same idea, longer method. Use one of the two. |
| `verification-before-completion` | Run the checks before you say the work is done. |
| `systematic-debugging` | Find the cause before a fix. |
| `ponytail` | Smallest change that solves the task. No bloat. |
| `ponytail-review` | Review a change against the real code. |
| `requesting-code-review` | Check the work against the request before a merge. |
| `brainstorming` | Use before a new feature or a design change. |
| `writing-plans` | Use when a task has many steps. |
| `executing-plans` | Use to run a written plan. |
| `planning-with-files` | Keep plan, findings and progress on disk for long work. |

### Later

| Skill | Why |
|---|---|
| `steam-publish` | Only if the game goes to Steam. Not needed now. |
| `godot` | Not used. The engine is LÖVE. |
| `market-research` | Only for a business decision. Not needed now. |

### Do not install

`godot`, `playing-card` art skills and any 3D skill. This game is 2D LÖVE.

### How to install

1. Open Settings, then Skills, in the app.
2. Add one skill at a time by name. Copy its text from the skill library.
3. Start a new chat after the install, so the agent sees the skills.
4. In the chat, read a skill before you follow it. Do not guess the method
   from the name.

## Machine setup

LÖVE is not on the build machine and there is no OpenGL. The game cannot
open a window there. Check the rules in the terminal instead.

Build Lua 5.1 once, then keep the binary:

```sh
cd /tmp
curl -sSL -o lua51.tar.gz https://www.lua.org/ftp/lua-5.1.5.tar.gz
tar xzf lua51.tar.gz
cd lua-5.1.5
make posix
cp src/lua /tmp/lua51
```

Run the checks from the project root:

```sh
/tmp/lua51 test/run_chess.lua
/tmp/lua51 test/run_cards.lua
for f in main.lua conf.lua src/*.lua src/ui/*.lua test/*.lua; do
  /tmp/lua-5.1.5/src/luac -p "$f" || echo "SYNTAX FAIL $f"
done
```

`/tmp` does not survive a restart. Build Lua again after a restart.

## File map

| File | Job |
|---|---|
| `main.lua` | Boot file. Hands LÖVE callbacks to the screen. |
| `conf.lua` | Window size and title. Keep it minimal for the browser build. |
| `src/chess.lua` | Rules. No `love.*`. |
| `src/cards.lua` | Card list, target rules, draw offers. No `love.*`. |
| `src/match.lua` | One game: board, hands, effects, clock. No `love.*`. |
| `src/bot.lua` | Elo levels and search. No `love.*`. |
| `src/ui/theme.lua` | Colours and fonts. |
| `src/ui/assets.lua` | CC0 pictures and sounds, quads. |
| `src/ui/board.lua` | Board draw, click to square, marks. |
| `src/ui/hand.lua` | Hand cards and the 3-card draw. |
| `src/ui/menu.lua` | Title screen. |
| `src/ui/app.lua` | Game screen and bot turn timer. |
| `test/run_chess.lua` | 32 rule checks. |
| `test/run_cards.lua` | Card, match and bot checks. |

## Rules for the next agent

- An illegal move must return `nil` and a message. It must not change the
  state. Keep the tests that prove this.
- Every new card needs a test with a fixed FEN position.
- Card code changes the match copy, not the old state. `Match.copy` does
  this work.
- A card that costs the turn flips `chess.turn` but does not add a full
  move. The card clock must not move.
- Add a card to the draw only when its `apply` function exists. This keeps
  an unfinished card out of a game.
- Sound and picture files stay CC0. Add every new file to `CREDITS.md`.
- Run both tests before a commit. Report the count you saw.
- The board cannot be viewed on the build machine. Say so. Do not claim the
  screen looks right.

## Current state

- All 53 cards are coded: 33 abilities and 20 curses, in 3 tiers.
- The game also has a profile, rating, XP, 24 achievements, an 8-stage
  campaign, 6 puzzles, a replay with PGN, hints, settings and 5 board themes.
- The bot uses cards with simple rules (Bot.tryUseCard).
- Two players can play on one screen with a pass-the-mouse reveal.
- Save and load work (S / L, and a LOAD GAME button on the title screen).
- Card-free mode works.
- Run the tests to see the current count. Do not trust a number in this file.
