# Backgammon Table

Offline Godot 4.7.2 / GDScript Backgammon for one player against a computer at four levels. Seeded dice, unlimited undo inside your own turn, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). 75 languages (machine drafts, native review pending).

## Rules as built
- 24 points, 15 checkers each. You move from point 24 down to point 1 (your home board is bottom right on screen); the computer moves the other way.
- Two dice, each moving one checker. Doubles give four moves. You must play as many dice as you can; if only one can be played it must be the larger.
- Landing on a lone enemy checker hits it to the bar; two or more enemy checkers block a point. A checker on the bar must enter first.
- Bear off once all 15 of your checkers are home: an exact die, or a larger die from your highest point.
- The first to bear off all 15 wins a single game. Gammon and backgammon scoring is off by default; "Gammon counts double" makes either worth 2. There is no doubling cube.
- The opening roll is one throw of two dice (ties throw again): the higher die plays first. A game number always opens the same way and rolls the same dice.
- House simplifications: moves are one die at a time; no tripling for backgammon; no Crawford or match play.

## Computer opponent
`scripts/judge.gd` is a small neural network (199 inputs, 48 hidden units) that estimates the chance to win a position. It was trained for this game by playing 700,000 games against itself (`art/train/td.c`; `export_weights.py` writes `scripts/judge_weights.gd`); no outside data or code was used. `scripts/ai.gd` looks at every way to play the roll. The four levels differ only in how much their estimates are blurred: Beginner 0.32, Easy 0.13, Medium 0.05, Hard none. It never sees dice before they are thrown. The analysis runs on a worker thread (`scripts/thinker.gd`).

## What decided it
`scripts/record.gd`. After every turn the change in your chance to win is split into what the roll allowed (the dice) and what was given away (the moves). 50 + dice + your moves + computer's moves is always 100 or 0. The estimate is the judge's: calibrated on self-play (`tests/test_judge.gd`), not checked by strong players.

## The same game with the dice exchanged
All dice follow from the game number and turns alternate without exception, so letting the other side open gives each side exactly the other's throws. Such games, and games played on from an earlier turn, count nowhere.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, hint, bear, win, gammon, lost, won, back, swap, swapped, dice, language, menu, help`; `mid@ja` shows one in another language.

## Tests
`bash tools/run_game_tests.sh games/backgammon-table`

## Languages and pictures
`python3 tools/i18n_build.py` checks `i18n/ui/*.json` and builds `strings.csv`; after a change to Chinese text run `tools/make_cjk_fonts.py`. `python3 tools/make_banners.py` makes the App Store banners and the Google Play header from `store/assets/backgammon-table/concepts`.

## Icon
The live icon stays; it changes only by the owner's decision.
