# Four in a Row Table

Offline Godot 4.7.2 / GDScript "four in a row" for one player against the computer (six levels), two players on one phone, or 150 "win in N" puzzles. Seeded games, unlimited undo, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). Neutral name and original art: no third-party brand or trade dress.

## Rules as built
- 7 columns, 6 rows. A disc dropped in a column falls to the lowest free space. Players alternate.
- Four or more of your discs in a row, across, up and down, or on a diagonal, wins. A full board with no four is a draw.
- Game numbers are seeded: odd games open with Player 1 (you), even games with Player 2 (the computer). A number always gives the same opener and the same Easy replies.
- Player 1 is a solid coral disc, Player 2 a ringed cream disc.

## Computer opponent
`scripts/ai.gd`, weakest to strongest. A share is the points scored against the level below, from random three-disc openings (`tests/test_levels.gd`, `tests/test_expert.gd`).

| Level | How it plays | Share |
|---|---|---|
| Gentle | seeded random; sees 70% of its wins and 45% of the blocks it needs | |
| Easy | takes a win, blocks a loss, else a seeded random column | 75% |
| Steady | Easy, but 7 moves in 10 look three plies ahead | 91% |
| Medium | negamax, depth 4 | 92% |
| Hard | alpha-beta, depth 7 | 75% |
| Expert | `scripts/deep.gd`: deepening search over 100,000 positions, on a thread | 84% |

Level numbers are stored in saves: 0 Easy, 1 Medium, 2 Hard (from 1.0), 3 Gentle, 4 Expert, 5 Steady. `AI.LEVEL_ORDER` is the order players see. Two wins or losses in a row offer the next level up or down on the end sheet. Search runs on 49-bit bitboards; equal scores go to the column nearest the middle.

## Puzzles
`scripts/puzzle_data.gd` holds 150 positions (50 win in 2, 60 in 3, 40 in 4), found and proven by `tools/gen_puzzles.c`: solid to move, exactly one first move wins in time, no faster win, nobody wins on the very next move, no two alike or mirrored. `scripts/puzzles.gd` judges every try with the same exact search, so any later move that still wins in time counts. A try that fails is not played: the board shows it and the answer that stops it as faint discs. `scripts/puzzle_desk.gd` keeps the table game on a shelf meanwhile. `tests/test_puzzle_proof_*.gd` prove all 150 again with the plain grid rules.

## Files
- `scripts/rules.gd` pure rules, `scripts/ai.gd` computer and hints, `scripts/main.gd` flow and saving, `scripts/board.gd` the board view, `scripts/disc.gd` drawn pieces and icons, `scripts/sheets.gd` help, menu and end sheets, `scripts/more_sheets.gd` the puzzle list, names and colors, `scripts/page_kit.gd` button styles, `scripts/save_file.gd` the save file, `scripts/qa_hooks.gd` staged boards, `scripts/kit/` the vendored parlor kit.
- `scripts/i18n.gd` languages, `scripts/font_fallbacks.gd` fonts for them (Chinese subsets: `tools/make_cjk_fonts.py`, rerun after changing the Chinese text); `i18n/src/*.json` string sources, `tools/build_strings.py` builds `i18n/strings.csv` (run it, then `--import`, after editing a source).
- Save file `user://four_in_a_row_v1.json` (version 1): game number, moves, opponent, tallies, undo marks, and the optional keys `level_wins`, `firsts`, `lang`, `streak`, `names`, `skin`, `puzzle`, `solved`, `puzzle_moves` and `table_mode`. Names never leave the device.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, win, board_win, draw, menu, help, helpkey, puzzle, puzzle_wrong, puzzle_done, puzzles, two, players`.

## Tests
`bash tools/run_game_tests.sh games/four-in-a-row-table`

## Icon
`icon.png` is the icon live on the App Store since 1.0.0. Replacing it is the owner's decision (see the 2026-12-17 run log for the suggested fixes).
