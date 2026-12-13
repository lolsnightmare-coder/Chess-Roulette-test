# Feature Specification: Screen Finish Pass

**Feature Branch**: `001-screen-finish`

**Created**: 2026-12-13

**Status**: Draft

**Input**: User request: "Continue and use speckit." The last design pass
changed the theme, the menu, the play screen and the card pieces. Four
screens were never looked at after that change. One open question about
piece clarity was not judged at real size.

## User Scenarios & Testing

### User Story 1 - The side screens look finished (Priority: P1)

A player opens Campaign, Puzzles, How to play and Last game. Each screen
must say what the player has done so far, and must not look like a
leftover of the old design.

**Why this priority**: These four screens are the only ones not checked
after the theme change. A screen with an old look breaks the "hand-made
game" impression.

**Independent Test**: Open each screen in a real LÖVE window at 1000x800
and read it. The header shows progress, every row fits, and no text runs
past its panel.

**Acceptance Scenarios**:

1. **Given** a profile with some stages won, **When** the player opens
   Campaign, **Then** the header shows how many stages are won, and every
   row shows its state in a word, not only in colour.
2. **Given** a profile with some puzzles solved, **When** the player opens
   Puzzles, **Then** the header shows the solved count, and a solved row
   looks different from an open row.
3. **Given** any tutorial page, **When** the player opens How to play,
   **Then** the page shows its place in the set, and PREV/NEXT are clear.
4. **Given** a game with no moves, **When** the player opens Last game,
   **Then** the screen says there is nothing yet and does not show an
   empty panel.

---

### User Story 2 - The play screen shows the card clock (Priority: P2)

A player can see when the next card draw comes.

**Why this priority**: The draw is the main hook of the game, and the
player cannot plan for it now.

**Independent Test**: Start a bot game. The right column shows "Next draw:
move N". The number matches `m.nextDraw` and counts down as moves pass.

**Acceptance Scenarios**:

1. **Given** a game with cards on, **When** the play screen draws, **Then**
   the hand column shows the move number of the next draw.
2. **Given** a game with cards off, **When** the play screen draws, **Then**
   the line is not shown.

---

### User Story 4 - The interface moves when used (Priority: P2)

The player asked for moving parts. The interface must answer the mouse and
must show a piece move, so it feels alive and hand-made.

**Why this priority**: A still menu feels like a mock-up. Small motion makes
the game feel made, not printed.

**Independent Test**: Move the mouse over a button and over a draft card.
Make a move and watch the piece slide. Turn card animations off and make a
move again.

**Acceptance Scenarios**:

1. **Given** the menu, **When** the mouse is over a button, **Then** the
   button gets a lighter fill and a brass line.
2. **Given** an open draw, **When** the mouse is over a card, **Then** the
   card lifts and gets a brass edge.
3. **Given** a legal move, **When** the move is applied, **Then** the piece
   slides from the old square to the new square in about 0.14 s.
4. **Given** the settings screen with card animations OFF, **When** the
   player moves a piece, **Then** the piece jumps with no slide.
5. **Given** a result toast, **When** the player opens Last game, **Then**
   no toast covers the title.

---

### User Story 3 - Every piece is clear on every theme (Priority: P3)

White and black pieces must be easy to tell apart on all five board
palettes at the real board size.

**Why this priority**: A chess game must show the pieces clearly. The
last report was not judged at real size.

**Independent Test**: Take a screenshot of the starting board on the
Walnut theme at 1x and zoom. Both colours are clear on light and dark
squares.

**Acceptance Scenarios**:

1. **Given** the Walnut theme, **When** the board draws at 1000x800, **Then**
   each white piece is clear on both square colours.
2. **Given** any theme, **When** a white and a black piece stand on a dark
   square, **Then** a player can name both colours.

### Edge Cases

- A stage button sits at the row edge; a long stage name must not touch it.
- The puzzle hint line can be longer than its column.
- A replay with more than 23 moves must not draw past the panel.
- `nextDraw` can be nil in an old save file.

## Requirements

### Functional Requirements

- **FR-001**: Campaign MUST show the won count in the header.
- **FR-002**: Campaign rows MUST show a state word: WON, OPEN or LOCKED.
- **FR-003**: Puzzles MUST show the solved count in the header.
- **FR-004**: Puzzles MUST tint a solved row and keep the button label.
- **FR-005**: How to play MUST show the page position with marks.
- **FR-006**: Last game MUST show a clear message when the game has no
  moves.
- **FR-007**: The play screen MUST show the next draw move when cards are
  on and the value is a number.
- **FR-008**: All four suites MUST pass after the change.
- **FR-009**: `smoke_ui.lua` MUST still draw every screen without error.
- **FR-010**: A button under the mouse MUST change its fill and line.
- **FR-011**: A draft card under the mouse MUST lift 6 pixels and show a
  brass edge.
- **FR-012**: A chess move MUST slide the piece for about 0.14 s, unless
  card animations are off.
- **FR-013**: A toast MUST NOT draw on a side screen.

### Key Entities

- **Profile**: rating, XP, stage flags, puzzle flags. The screens read it.
- **Match**: `nextDraw` is the move number of the next clock draw.

## Success Criteria

- **SC-001**: A player can tell a won stage from an open stage from a
  locked stage in under 2 seconds.
- **SC-002**: The card clock is visible on the play screen at all times
  during a game with cards on.
- **SC-003**: All screens fit 1000x800 with no text past a panel edge.
- **SC-004**: Four screenshots from a real LÖVE window show the four side
  screens.

## Assumptions

- The window stays at 1000x800.
- The profile in the test machine may be empty; an empty profile must
  still look finished.
- The piece art does not change in this pass. The check is about size and
  contrast only.
