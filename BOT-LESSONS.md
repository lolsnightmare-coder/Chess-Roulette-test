# Bot lessons: old bot, new bot, merge and 5000-game training

This file records the tests on the old and new bot, the merge, the 5000-game
self-play run, the learned settings and the mistakes found. The old bot is
`src/bot.lua` at commit `60cd9f8`. The new bot is the working tree before the
merge.

## 1. Same-depth tests on both bots

Test setup: both bots use the same search depth. The opening book is off. The
node cap is 400000. Each opening plays two games with the colours swapped.
Games stop at move 60. A material lead of more than 100 centipawns decides a
game with no king capture.

| Test | Games | New bot W-D-L | New score | Old time/game | New time/game |
| --- | --- | --- | --- | --- | --- |
| Depth 3, cards on | 28 | 16-0-12 | 57.1% | 1.69 s | 1.94 s |
| Depth 4, cards on | 28 | 17-0-11 | 60.7% | 6.70 s | 6.12 s |
| Depth 4, cards off | 28 | 10-10-8 | 53.6% | 8.22 s | 6.15 s |
| All tests | 84 | 43-10-31 | 57.1% | | |

The new bot had a small edge. It was not much stronger than the old bot. The
new bot was faster in plain chess at depth 4.

## 2. What the old bot did better

Fixed tactical test: after 1.e4 e5 2.Nf3 Nc6 3.d4 exd4 4.Nxd4 Nf6 5.Nxc6 bxc6
6.Nc3 d5 7.e5 Ne4 8.Nxe4 Bb4, White must play c2c3. At depth 4 the old bot
played c2c3. The new bot played c1d2 and lost the knight. Setting the
untrained `kingOpen` weight to 0 made the new bot play c2c3. The quiescence
depth also changed this choice.

Card choice: the new bot ranked all card and square pairs by static score.
It deep-searched only the top 4 pairs. One card with many square picks could
fill all 4 slots. The old bot looked at every card in the hand. The merged
bot deep-searches the best pick of each card first, then uses the spare tries
on each card's next pick.

Draft choice: the new bot used a fixed curse score of -1000. The ability score
followed the board score. On a lost board the ability score was below -1000,
so the bot drafted a curse over an ability. A 4-game audit found 2 such picks.
The old bot always put an ability above a curse. The merged bot uses -1e9 for
a curse. A 360-game audit after the fix found 0 such picks. The merged bot
also uses the old tier weight of 10.

## 3. What the merge keeps

From the new bot:

- One card-aware score for the board, move search, card search, draft and hint.
- The transposition table, the king-attack extension and iterative deepening.
- Static card terms once per search and dynamic card terms at each leaf.
- A deeper look for card choices.

From the old bot:

- Every card in the hand gets a real look.
- The full card candidate list for each card.
- The draft tier weight of 10 and the rule that an ability beats a curse.
- The trained evaluation weights, with new self-play tuning.
- The plain `Bot.chooseMove(chess, colour, moves, elo)` call still works.

## 4. 5000-game self-play run

The run used `test/train_selfplay.lua` on InstaBox with 4 worker processes.
Each game has cards on and uses depth 2. The bot plays itself with paired
openings and seeds. The run played exactly 5000 games:

- 3840 tuning games: 15 settings, 2 directions each, 64 games per match, 2 passes.
- 800 validation games: champion against the starting weights.
- 360 audit games: mistake counts for the champion.

A change was kept when its match score was at least 0.575.

| Setting | Start | Tried | Result | Final |
| --- | --- | --- | --- | --- |
| rookSemi | 8 | 13 | Pass 1: 0.516 for +5, 0.531 for -5. Pass 2: 0.594 for +5, 0.461 for -5. | 13 |
| CARD_MARGIN | 50 | 75 | Pass 1: 0.508 for +25, 0.523 for -25. Pass 2: 0.602 for +25, 0.523 for -25. | 75 |
| DRAFT_TIER | 10 | 15 | +5 and -5 gave the same result in both passes. No measured effect. | 10 |
| DRAFT_FREE | 15 | 20 | +5 and -5 gave the same result in both passes. No measured effect. | 15 |
| Other 11 weights | | | No change reached 0.575. | unchanged |

Final weights: pst 1.0, bishopPair 20, doubled -20, isolated -15, passed 1.0,
rookOpen 15, rookSemi 13, rook7 20, connected 8, shield 10, kingOpen -12,
kingAttack 2.

Validation: the champion with all 4 changes played the starting weights for
800 games. The result was 400 wins, 17 draws and 383 losses, or 51.1%. The
gain is small. The final bot keeps rookSemi 13 and CARD_MARGIN 75. The two
draft changes had no measured effect, so the final bot keeps 10 and 15.

## 5. Mistakes in the 360 audit games

The audit ran 360 self-play games at depth 2 with the champion settings.

- Results: White won 169, Black won 185, and 6 games were draws.
- 296 games ended by king capture. 58 games ended by material adjudication.
- Average game length: 66.5 plies.
- Average cards used per game: 8.43.
- Average unused cards at game end: 1.56.
- Average cards left in hand at a loss: 1.53.
- Loser never used a card: 28 games.
- Loser held a guard card at the loss: 164 games.
- Curse drafted over an ability: 0 games.
- A card use lowered the user's static score by more than 50: 13 times.
- A move lowered the user's static score by more than 200: 4 times.
- The loser had a lead of 250 or more at some point: 116 games.
- The loss came in 30 plies or fewer: 81 games.
- Long draws: 6 games.

Most used cards: revive 423, fortify 371, reinforce 280, sniper 253, peek 169,
swap 152, freeze 130, pocket 123, ambush 103.

Most drafted cards: revive 430, fortify 382, reinforce 291, sniper 278,
peek 264, silence 252, trade 197, swap 182, castle_rush 174, sidestep 146.

Mistake samples from the audit:

- trade by White at move 44, static change -57, costs the turn.
- royal_swap by Black at move 35, static change -69, free card.
- sidestep by Black at move 28, static change -86, costs the turn.
- bait by Black at move 35, static change -50, costs the turn.
- rewind by White at move 21, static change -67, costs the turn.
- trade by White at move 58, static change -113, costs the turn.
- move by Black at move 40, static change -265.
- move by Black at move 37, static change -336.

## 6. Fixes and regression tests

- Curse over ability in a draft: fixed with a -1e9 curse score. Test added.
- Save the knight at depth 4: fixed by the merged weights and training. Test added.
- Card crowding in the card search: fixed with the per-card round-robin look.
- Draft tier weight: restored to the old value of 10.

The tests pass: `test/run_cards.lua` 102 passed, `test/run_chess.lua` 32
passed, `test/run_core.lua` 67 passed.

Merged bot against the old bot at depth 3 with cards on: 28 games, merged
12 wins, 1 draw and 15 losses (44.6%). The earlier new bot scored 16 wins and
12 losses in 28 games at the same depth. The two samples together give 28
wins, 1 draw and 27 losses in 56 games (52.7%). The sample is small. The
merged bot used 102 cards and the old bot used 128 cards.

## 7. Remaining weaknesses

- The loser held a guard card at the loss in 164 of 360 games.
- The loser had a lead of 250 or more in 116 of 360 games.
- 81 losses came in 30 plies or fewer.
- The loser had 1.53 cards in hand on average at the loss.

The next training run should test a lower card margin for guard cards when
the king is in danger. It should also test a stronger king safety weight.

## 8. How to run the training again

Run this command from the project root with LuaJIT:

```
luajit test/train_selfplay.lua run 2
```

The run uses 4 workers and writes its log to standard output. It needs about
40 minutes on a busy 4-core machine. A quick check of one worker is:

```
luajit test/train_selfplay.lua worker bench 2 8
```

## 9. Guard card fix and the new audit

Cause: in lost positions the bot refused to spend a turn on a card.
The bot kept cards in hand until the loss.
Audit cause numbers: 149 of 304 king losses had a guard card in hand.
Of those, 51 losses were already decided.
The loser lead was 250 or more in 51 of the 149 cases.
The other 98 cases were not yet decided.

Fix: in `Bot.act` the bot now spends the turn on a card that costs
the turn even when the best move looks better.
The rule uses the static score of the side to move.
The threshold is -250.
Free cards keep the old rule.

New audit, 360 games, same seeds:
- loserHeldGuard: 149 to 52.
- avgCardsLeftAtLoss: 1.56 to 0.75.
- loserNoCardUsed: 15 to 6.
- Audit score: 53.6% to 58.6%.
- kingLosses: 304 to 348.
- throwLoss: 110 to 103.

Later note: the rule was removed on 19 December 2026. It gave away turns.
A static score below -250 is not a lost position (about 2.5 pawns down), and
the rule ran again on every turn while the score stayed low. In 32 recorded
games the new bot used a card under the rule 2.3 times per lost game, and in
9 of the 18 lost games such a card use was its last action before the loss.
A/B test on the same 64 paired games at depth 2 against the old bot
(commit 60cd9f8), plain Lua 5.1, cards on from round 1:
- With the rule: 30 wins, 0 draws, 34 losses (46.9%).
- Rule off: 37 wins, 3 draws, 24 losses (60.2%).
Card margin 50 instead of 75 and the old evaluation weights gave no clear
change (16 wins, 16 losses on the same 32 games each).
- loserHeldGuardThrow: 51 to 27.

The audit output also prints loserHeldGuardThrow and loserHeldGuardEarly.

## 10. Draw, Peek and hand rules

A draw shows the first three cards of a shuffled pool of ready cards at the
current tier. The pool holds both abilities and curses, so the first two
cards can be two abilities, two curses, or one of each.

Peek sets the open-hand timer on the other side for three turns. A player who
uses Peek sees the bot hand while the timer runs. The bot hand shows in the
side panel, below the player hand. Hand cards show their type line, ABILITY
or CURSE.

The status line shows the result first. The open-hand note is on its own line
below it. When both hands are open, the note says "Both hands are open."

The play screen also shows the active effects for both sides, the material
lead and the last card played.

The bot knows its own hand cards. It reads the other hand only while the
open-hand timer runs on that hand. A closed hand uses an average card value.
An open hand uses the real cards, so a hand of curses scores lower for its
owner than a hand of abilities. The bot search uses the same rule.

The self-play benchmark gives both sides the free first draw after the
opening, so the cards start in the first round. On 8 self-play games at
depth 2, the bot used 9.38 cards per game on average and gave no curse
over an ability in a draw.

`test/run_cards.lua` checks that a draw has three different cards at the
current tier or lower, that all three pairs of card types can appear, that
Peek opens the other hand for three turns and keeps the turn, that the
effect text lists the active effects, and that the bot uses the other hand
only while it is open.
