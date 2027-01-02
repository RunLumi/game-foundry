# Region Digits — design brief (draft)

Status: **draft, not reviewed.** This file is the game's own design contract. It replaces nothing in the root `DESIGN.md`. Product facts come from [the brief](docs/brief.md).

## Audience and accessibility

- Adults 40+ who know logic grids. Not everyone has good near vision or fine touch, so targets and text are large by default.
- Minimums for every screen: text 16 px or larger, touch targets 44 px or larger, WCAG AA contrast for text (AAA is the goal), and no state shown by colour alone (a digit is always written out, and an error also has a mark).
- Reduced motion: no animation is needed to understand any state.

## Job and success condition

- Finish a board without help and know why a move was wrong.
- Success: the board shows one completed state with no error marks, and the run is saved on exit.

## Design thesis

A quiet paper-and-ink board: regions are drawn as clear outlines, not as colour fills, so a region is still readable when it is the same colour as its neighbour. The one signature moment is the last digit landing in place, with a single soft stroke around the finished region.

## Information architecture and primary interaction

- One screen: the board, a digit pad under it, and Undo, Restart and Next.
- Tap a cell to select it, then tap a digit. Tapping the selected digit again clears the cell.
- The header holds the "?" button (planned) and the board number. No other text on the play screen.

## Typography and colour

- Type pairing: to be chosen from two open-licence families; not chosen yet.
- Palette tokens: not chosen yet. Two titles must never share both palette and type pairing.

## Motion

- Digit placement: 120 ms fade. Error mark: a short underline, no shake.
- All motion is optional in Settings (planned).

## Copy voice

- Short and plain. No praise of the player, no streaks, no countdown.

## Return nudges (concept only, not built)

- Idea: the next board is unlocked by the region the player last worked on, shown as a small outline on the home view.
- Every nudge line must be written by hand and reviewed before it ships. None is written yet.

## Anti-patterns

- No timer, no lives, no streak pressure, no ads, no purchases needed to finish a board.
- No digit hints that reveal the full solution.
- No colour-only cues, no tiny digits, no flashing.
