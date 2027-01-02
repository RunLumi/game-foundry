# Region Digits — building (rules, solver, generator)

**Status: building.** This is the first slice of a new game from [top-250 rank 24, Suguru / Tectonic](../../docs/portfolio/top-250.md). It has no play screen yet, no signed build, no store record and no store pictures. **Not submitted to any store. Demand not validated. Age fit not validated.**

- Product brief and competitor check: [docs/brief.md](docs/brief.md)
- Design draft: [DESIGN.md](DESIGN.md)
- Discovery record: [docs/discovery.json](docs/discovery.json)

## The puzzle

The board is split into connected regions of 2 to 5 cells (the generator uses mostly 3 to 5). A region of N cells holds the digits 1 to N, each once. Equal digits never touch, orthogonally or diagonally. Some digits are given; each board has exactly one completed answer.

## What is in this slice

| File | What it does |
| --- | --- |
| `scripts/suguru/grid.gd` | The rules: neighbours, conflicts, the list of broken rules, completeness. No randomness. |
| `scripts/suguru/solver.gd` | Counts solutions up to a limit, branching on the most constrained blank cell. |
| `scripts/suguru/generator.gd` | Seeded boards: cut regions, fill an answer, remove clues while the answer stays unique. |
| `tests/test_grid.gd` | Rule checks on a hand-made board. |
| `tests/test_solver.gd` | Known unique, several-answer and contradiction boards, plus a brute-force counter as an independent oracle on every subset of clues of two boards. |
| `tests/test_generator.gd` | Generated 5x5, 6x5 and 6x6 boards: valid regions, one solution, clues agree, repeatable by seed. |

## Run the tests

Godot 4.7.2 (standard, headless):

```bash
godot --headless --path games/region-digits --script res://tests/test_grid.gd
godot --headless --path games/region-digits --script res://tests/test_solver.gd
godot --headless --path games/region-digits --script res://tests/test_generator.gd
```

The generator suite takes about 20 seconds.

## Results of the run that wrote this slice

Godot 4.7.2 stable, headless, macOS, 2027-01-02:

- `test_grid`: 10 of 10 checks passed, exit 0.
- `test_solver`: 55 of 55 checks passed, exit 0. The solver matched the brute-force counter on all 24 clue subsets.
- `test_generator`: 29 of 29 checks passed, exit 0, about 19 seconds after the fill budget change (57 seconds before it).

## What we learned while building it

Random cuts into many small regions almost never have an answer. Every region needs a 1, and no two 1s may touch, so the number of regions is capped by the largest set of cells with no two touching (9 on a 5x5 or 6x6 board). The generator now rejects cuts above that cap and prefers regions of 3 to 5 cells, and it tries up to 600 cuts per seed.

Timing, measured headless on this Mac after the fill budget was lowered to 2,000 search steps per cut (12 seeds each):

| Board and clues kept | Mean | Worst |
| --- | --- | --- |
| 5x5, target 11 | 0.44 s | 1.5 s |
| 6x6, target 14 | 1.2 s | 3.5 s |
| 7x7, target 18 | 39 s | 86 s |

So 7x7 is too slow to generate on a phone, and boards above 6x6 should be generated offline and shipped as verified data. Boards above 7x7 were not tested, and the generator can return an empty result (callers must handle it). A separate reviewer found no correctness bugs in the rules, the solver or the generator's output; its timing finding is the one above.

## Not built yet (next steps, in order)

0. Decide how boards reach the player: pre-verified puzzle data built offline (recommended; the generator's 7x7 time rules out on-device generation) or on-device generation for 5x5 to 6x6 only.
1. Play screen: tap a cell, tap a digit, Undo, Restart, Next; no timer.
2. Help sheet behind "?" with the rules and a "Why?" note for the last hint.
3. Saved progress, offline resume, backup and restore.
4. Telemetry wiring (`python3 tools/sync_foundry_telemetry.py region-digits`) and the privacy answers that match it.
5. English text only for now; the 30-language rule applies before any submission.
6. Icons, feature graphic, screenshots from the real build, both App Store banners (Codex imagegen), store copy.
7. A signed build from a Mac, the App Store record (after the owner's browser-account check), upload, submission.
8. Playtest with ten adults aged 40+ (the stop condition in the brief). Not run.
