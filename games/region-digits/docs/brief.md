# Region Digits — product brief

Status: **building** (launch-factory run 20270102-163739-83639, 2027-01-02). Demand not validated. Age fit not validated. Name not cleared for trademarks. Queue: [top-250 rank 24, Suguru / Tectonic](../../../docs/portfolio/top-250.md).

## User and job

- **User:** adults 40 and older who already solve logic grids (Sudoku, Kakuro, Nonogram players), on a phone, offline.
- **Job:** finish a board of 5×5 to 7×7 regions without help, without a timer, with undo, and see why a move is wrong.

## Search hypothesis

- Primary (US, en-US): `suguru puzzle offline`. Secondary: `region number puzzle`, `logic grid offline`.
- Search volume: **unknown**. Not measured in this run.

## Competitors (listings seen 2027-01-02 in search results; not installed, reviews not read)

| # | App (store ID) | Link | What the listing says that we saw |
| --- | --- | --- | --- |
| 1 | Puzzle Suguru (6760218953) | https://apps.apple.com/us/app/-/id6760218953 | Free with optional purchases; iOS 17 or later; offline play named in the listing. |
| 2 | Suguru (1441239692) | https://apps.apple.com/us/app/suguru/id1441239692 | Free; 6,000 levels; iOS 13 or later. One review snippet says the developer seems to have stopped updating. |
| 3 | Suguru & Variants by Logic Wiz (1667284679) | https://apps.apple.com/us/app/id1667284679 | Free with purchases; iOS 15.6 or later; variants. Offline not confirmed from the snippet. |
| 4 | Tectonic \| Logic puzzles (1628584293), Keesing Digital | https://apps.apple.com/app/id1628584293 | Free with purchases and ads; no-ads purchase listed at US$1.99 in one storefront; lists "suguru" among its alternative names. |
| 5 | Tectonic (1021176109), Keesing Media | https://apps.apple.com/us/app/tectonic/id1021176109 | Free download with credits. Two single review snippets: only five puzzles per category free; the app hung on the weekly puzzle. |

- **Recurring complaint:** **not established.** Two single reviews appear in snippets (free puzzle limits; a hang at launch). That is far below a sample of 30, so it stays a hypothesis.
- Prices differ by storefront; the figures are snapshots from search results.
- Ratings and review counts: **unknown**. Not read in this run.

## Our measurable advantage (hypothesis until tested)

1. Every board in the free build is playable with no purchase and no ads. Competitors 4 and 5 sell more puzzles or ad removal.
2. Fresh install, airplane mode, cold start: a board can be finished with no network and no account.
3. Every shipped board is checked by the solver to have exactly one solution (test `test_generator.gd`).
4. No timer anywhere; undo on every move; a "Why?" note for the last hint (planned, not built).

**Not shown:** none of these is measured against a competitor yet. No side-by-side run has been made.

## Rules (our own rule set, written from the genre's public description)

- The grid is split into connected regions of 1 to 5 cells.
- A region of N cells holds the digits 1 to N, each exactly once.
- Equal digits never touch, orthogonally or diagonally.
- Some digits are given. A board has exactly one completed solution.

## Distinctness check against our catalog

- Killer Sudoku Table uses cages with sums. Kropki Pairs uses dot clues. Still House uses shaded rooms. Shikaku Garden uses rectangles. Every Field Once uses a road. Region Digits uses region sizes and the no-touch rule; its screens, names and art are its own.
- Distinct rules do not prove a distinct product; this is a hypothesis for review.

## Stop condition

- Stop or pivot if a playtest with ten adults aged 40+ (**not run yet**) finishes fewer than seven of the first 6×6 boards unaided.
- Stop if a side-by-side check shows that a free offline rival already covers every size, undo and explanation with no purchase. (Not run yet.)

## Not checked in this run

Phone, tablet and simulator screens; any build for iOS or Android; players of any age; rivals side by side; native review of any language; store pictures and banners; telemetry wiring; the help sheet and text budget; the nudge rules; localization beyond English.
