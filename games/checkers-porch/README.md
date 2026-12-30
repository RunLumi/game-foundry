# Checkers Porch

American checkers (English draughts) for a phone: six neighbours from beginner to expert, or two players on one phone. After a lost game it shows the last turn at which you were still level and lets you play on from there. An evening game on a painted porch, with no ads and no account.

Live on the App Store and Google Play; store states are in `store/release-status.csv`. Age fit is not validated.

## Rules (the documented variant)

- 8 x 8 board, 32 dark squares. You play Dark from the bottom and move first.
- Men move one diagonal square forward. Kings move one diagonal square in any direction (no flying kings).
- Jumps are required by default: capture an adjacent enemy by landing on the empty square beyond. Men capture forward only; kings capture in all four directions. Casual play (Menu, "Jumps are required" off) makes jumps optional.
- When several captures exist you may choose any of them (no majority rule).
- A multi-jump continues with the same piece and must be completed. A man that reaches the far row is crowned and its move ends there, even if a king could jump on.
- You win when the other side has no piece or no legal move.
- Draw: 80 plies in a row with no capture and no man move, or the same position with the same side to move a third time. The status line warns at the second time.

## Play

Tap a dark piece (the ones that can move are ringed), then tap a dotted square. Multi-jumps continue on the next tap, or by themselves when only one way on remains. Undo takes back your move and the reply. Hint shows Rosa's best move as an arrow; the reason is under "Why?" in the "?" sheet, which also has the rules in three steps and a key for every mark.

**After a loss** the result card names the last level turn. "Play on from there" goes back with the better move shown; that game is practice and changes no record. After a win the card offers the next neighbour up, after two losses in a row the one below.

**Two players on one phone:** choose it in the Menu (next game). Dark plays from the bottom, Light from the top; no records are kept.

The Menu has the opponents, optional jumps, pieces at risk, Reduce motion, Sound, Vibration, Larger text, High contrast, the statistics switch (store builds), the language, records and the porch ledger.

## Layout

- `scripts/rules.gd` pure rules. `scripts/swift.gd` the search on bitboards. `scripts/ai.gd` the six neighbours. `scripts/look_back.gd` the last level turn. `scripts/thinker.gd` runs them on a thread (in headless runs they answer at once).
- `scripts/main.gd` flow and saving; `page.gd` builds the play page, `talk.gd` the status texts, `sheets.gd` and `help_sheet.gd` the sheets, `board.gd`, `piece.gd`, `marks.gd`, `plaque.gd`, `icons.gd` the views, `qa_hooks.gd` staged states.
- `scripts/i18n.gd`, `language.gd`, `fit.gd` languages, switching and text that steps down to 16 px. After editing `i18n/ui/*.json` run `python3 tools/i18n_build.py`, then `tools/make_cjk_fonts.py` if Chinese changed, then import.
- `scripts/kit/`, `scripts/foundry/`, `scripts/telemetry/` and `addons/` are vendored; do not edit them here.
- Save file `user://playtest_v1.json` (version 1), written atomically. New in 1.1.0: `finished`, `lost_run`, `practice`, `lang`; the record lists may have up to six places.

## Tests

```bash
bash tools/run_game_tests.sh games/checkers-porch
```

`test_swift.gd` checks the search against the published perft counts for English draughts and against `rules.gd`; `test_levels.gd` and `test_manners.gd` the neighbours; `test_look_back.gd` and `test_go_back.gd` the look back; `test_fit.gd` seven screen sizes; `test_locales*.gd` every language in four parts.

Captures: `tools/qa_shot.gd` with `launch`, `mid`, `win`, `loss`, `back`, `draw`, `menu`, `help`, `languages`, `crown`, `jump`, `risk`, `two`, `two_win`. Icon art: `python3 art/make_icon.py`.
