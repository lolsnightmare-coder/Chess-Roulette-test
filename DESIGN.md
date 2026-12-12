# Chess Roulette — design notes

Notes only. No code yet.

## Pitch

Normal chess, with hidden cards. You win by capturing the enemy king. Every 5 full moves, each player gets one
Roulette draw: 3 cards, pick 1. Only the owner sees the cards. A card gives
an ability or a curse. Cards may break the normal chess rules.

## Win rule

- No check and no checkmate. The king is a normal piece and can be captured.
- You win when you capture the enemy king.
- The king may move to a square that an enemy piece attacks. Castle through,
  into or out of an attacked square is allowed.
- There is no stalemate. A draw happens only by agreement or at move 200.
- A player who loses the king loses the game.
- A card that leaves your king in reach of the enemy loses the game, the same
  way a normal move does.

## Setup

- One screen. One player against a bot, or two players on the same screen.
- No network and no server. All game state stays in the local game.
- The turn view hides the hand of the other player. On a bot turn, the
  player's hand is hidden.
- A card goes only to its owner. The opponent sees the result of a card, not
  the card.
- Cards can be held and used at any time on the owner's turn.
- A player can hold a maximum of 3 cards.
- The bot must not use knowledge of the player's hidden cards.

## Draw

When the card clock gives a player a card, the game shows that player 3
cards. Each card shows its name, its tier and a description of what it does.
The player picks one. The other 2 cards are lost.

- If the hand is full (3 cards), the player gets no new draw.
- Only the owner sees the 3 cards and the hand.
- Each draw offers 1 ability, 1 curse and 1 free choice. A draw never shows 3
  cards of the same type.
- Card text is one short sentence, with an icon and a colour: green for an
  ability, red for a curse. A player must understand a card in 5 seconds.
- Every card costs the player's turn, unless the text says "free action".

## Tiers

Cards come in 3 tiers. Strong cards arrive later, so the game does not end
early.

| Tier | First offered | Power |
|---|---|---|
| 1 | move 6 | One move of value |
| 2 | move 20 | Two moves of value, with a cost |
| 3 | move 32 | Changes the board. Rare. |

- A tier 3 card is never offered before move 32.
- A draw offers cards from the tier that is open, plus 1 from a lower tier.

## Card clock

- **First turn:** before the first move of the game, each player gets one
  free draw. This is the starting ability. Both players draw at the same
  time.
- After that, one card for each player after every 5 full moves (each player
  moved 5 times). First clock card at move 10.
- Card use does not count as a move for the clock.
- Hard limit to stop stalling: no cards after move 50, or one card per clock
  tick only.

## Abilities

### Tier 1

- **Revive** — bring back your captured piece. You still move this turn. The
  piece goes to its old square, or the nearest empty square on the same file.
- **Swap** — swap one of your pieces with one of the opponent's pieces.
- **Trade** — remove one of your own pieces and one opponent piece of the
  same value or lower.
- **Castle Rush** — castle, even if your king or rook has moved.
- **Sidestep** — move one of your pawns one square sideways.
- **Reinforce** — change one of your pawns into a knight, bishop or rook.
- **Silence** — the opponent cannot use cards for 2 turns.

### Tier 2

- **Revenge** — capture the piece that took your piece, and put your piece
  back on the board. You lose your turn.
- **Teleport** — move one of your pieces to any empty square.
- **Shield** — pick one of your pieces. No one can capture it for 3 turns.
- **Double Step** — move the same piece twice. The second move cannot
  capture.
- **Freeze** — pick one opponent piece. It cannot move for 3 turns.
- **Escape** — move your king to any empty square. If there is no empty
  square, the card goes back to the hand.
- **Bunker** — your king cannot be captured for 1 turn. The opponent's
  capture is refused.
- **Rewind** — undo the opponent's last move.
- **Copycat** — copy the last card the opponent used.
- **Pocket** — keep one of your captured pieces in hand. Drop it on any
  empty square on a later turn.

### Tier 3

- **Spy** — one opponent piece becomes yours. The opponent still sees it as
  their piece. You move it once, then it goes back.
  - Tell: on the opponent's next turn, the piece shows a mark for one turn.
  - If the piece has no legal move, the card goes back to the hand.
- **Bribe** — one opponent pawn becomes your pawn for the rest of the game.
- **Summon** — put a new knight on an empty square on your first two ranks.
  Limit one Summon knight on the board.
- **Demolish** — remove one opponent piece. You lose your turn and one of
  your pawns. No kings.
- **Promote** — promote one of your pawns on the fifth rank or higher.
- **Twin** — make a copy of one of your pieces on an empty square next to it.
- **Bait** — swap the squares of your king and one of your other pieces.

## Curses

### Tier 1

- **Anchored** — your next move must be a pawn move.
- **Heavy Hands** — your next move cannot capture.
- **Crossed Wires** — your next move must use the piece you moved last.
- **Narrow** — you cannot move to the a-file or the h-file for 2 turns.

### Tier 2

- **Rust** — one of your rooks cannot move for 3 turns.
- **Meltdown** — one of your knights cannot move for 3 turns.
- **Open book** — your opponent sees your hand for one turn.
- **Frozen King** — your king cannot move for 2 turns.
- **Blind Spot** — one of your own pieces is hidden from you for 3 turns.
  You cannot move it.

### Tier 3

- **Skip** — you lose your next turn.
- **Mute** — you cannot use cards for 3 turns.
- **Bleed** — remove one of your pawns.
- **Shuffle** — one random piece of yours jumps to a random empty square.
- **Tax** — you lose one card from your hand at random.
- **Bounty** — the opponent gets one free draw.

## Card audit for king capture

Cards can now win the game directly, so the king needs a shield at the rules
level.

### New global rules

- A card never picks the enemy king as a target. This covers Swap, Trade,
  Freeze and Demolish.
- A card never picks your own king, except Bunker, Escape and Bait.
- A card never moves a king, except Escape, Bait and the Shuffle curse. The
  Shuffle curse never moves a king.
- The drop from Pocket is your move for that turn. It is not an extra action.

### Broken combos found and fixed

| Combo | Why it breaks | Fix |
|---|---|---|
| Swap + enemy king | Swap the king onto a square your piece attacks, then take it | King cannot be a target |
| Freeze on the enemy king + Teleport | The king cannot run for 3 turns | King cannot be a target |
| Shield on your own king | The king cannot be captured for 3 turns | Shield cannot pick a king |
| Blind Spot on your own king | You hide your own king from yourself | Blind Spot cannot pick a king |
| Trade with the king | The king has value 0, so it counts as "lower" | King cannot be a target |
| Shuffle moves your king | A random square can lose the game for you | Shuffle never moves a king |
| Rewind after a king capture | The game has already ended | Rewind cannot undo a king capture |

### Combos kept on purpose

- **Revenge** may take an enemy king that captured your piece. This is a real
  trap: do not take a Revenge piece with your king.
- **Double Step** may reach and take the king. That is the point of the card.
  Limit: the second move cannot take the king. Reason: the card would win
  with no reply.
- **Bunker** lets you leave your king in reach for 1 turn. It costs a card
  and a turn, so it is fair.
- **Summon**, **Twin** and **Pocket** can put a piece next to the enemy king.
  Each costs a turn, so the opponent gets one move to answer.

## Rules decisions

- Cards may break normal chess rules.
- A king capture ends the game at once.
- A card that leaves your king in reach of the enemy loses the game.
- A reload must return the hand to the owner.
- A card is worth about one move. A card that wins a piece and gives a move
  is two moves, so it needs a cost.
- Every card must have a cost or a counterplay. No card wins the game alone
  on the first turn.
- Test the first clock card at move 6 and at move 10. Pick the better one
  after play tests.
- The opponent sees a mark when a player holds at least one card, and not
  which card. The mark shows on the turn banner.
- Add a card-free mode. One flag in the settings.
- Test the engine without a window. A scripted match: moves in, board out.
  This runs in the workspace, so the rules can be checked before any screen
  work.

## Bots and Elo

- No network. The bot plays in the same game.
- Each bot has an Elo label and a style. The Elo label is a guide for the
  player. The real strength comes from the search depth, the blunder chance
  and the clock.
- Honest limit: a small Lua engine is not Stockfish. The labels are
  approximate and must be checked with test matches.

| Elo | Search | Blunder chance | Cards |
|---|---|---|---|
| 600 | 1 ply | 1 move in 3 | Random use |
| 900 | 1 ply, material only | 1 in 5 | Simple use |
| 1200 | 2 ply | 1 in 10 | Simple use |
| 1600 | 3 ply, alpha-beta | 1 in 25 | Good use |
| 2000 | 4 ply, alpha-beta, move order | 1 in 100 | Good use |

- "Blunder chance" is the chance to pick a random legal move instead of the
  best move. This is the main tool to set the strength.
- Card use rules for the bot: use a card when it wins material or saves
  the king. Else keep it. A tier 3 card is used when it takes the enemy
  king.
- Test each level: play 20 scripted games against the next level down. Move
  the label if the win rate is far from 50%.
- The player picks a level before the game. Show the Elo number, not
  "Easy/Hard".

## Reference: Nerf Chess (nerfchess.com)

Nerf Chess is a real browser game with a similar idea. Good points to copy:

- A card costs your turn. Extra-move cards are free actions.
- Cards come in tiers and grow in power during the match.
- The draft offers 2 or 3 cards, and the player can skip a draw.

Points to keep our own:

- We also use king capture: no check, no checkmate.
- We keep the normal starting position.
- Our curses are in the same deck as abilities. Nerf Chess keeps curses for
  the opponent.

## Removed or dropped

- **Flipside** — took both armies. Removed by the designer: it is an
  advantage card.
- **Two screens and the network server** — dropped. Bots replace them.

## Work estimate

About 60 hours of coding, tests and fixes. One person, by hand.

| Part | Hours |
|---|---|
| Chess engine, rules and terminal tests | 8 |
| Board screen, input, move animation, sound | 10 |
| Card system: draft, hand, descriptions, icons | 12 |
| 22 abilities and 15 curses, with tests | 14 |
| Bots: 5 Elo levels and tuning | 8 |
| Menus, settings, save, polish, bug fixing | 8 |
| **Total** | **60** |

Risk: the card part can grow. Spy, Pocket, Twin, Rewind and Copycat need
special code and their own tests. Each hard card is about 1 to 3 hours.

## Open questions

- How long does the mark on the turn banner stay?
- Bot level for the first build. 1200 is enough to test the cards.
- Do two players on one screen keep the secret cards? A "pass the mouse"
  screen is needed.
- Do we add a skip option to a draw? Nerf Chess has one.

## Build order (when coding starts)

1. Chess engine: moves and king capture. No check rule. Test with a
   scripted match in the terminal.
2. The board screen for one player.
3. Bot with 3 Elo levels: 600, 1200, 2000.
4. Tier 1 cards, then Tier 2.
5. Hidden cards: Spy, Bribe, Blind Spot.
6. Tier 3 cards.
7. Card-free mode flag.
