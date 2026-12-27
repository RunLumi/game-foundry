# Hearts Table

Offline Godot 4.7.2 / GDScript Hearts: you against three computer players. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## House rules
- Four players, each for themselves. 52 cards, 13 each.
- Before each hand, pass three cards: left, right, across, then a hand with no passing, in turn.
- The two of clubs leads the first trick. No heart or queen of spades on the first trick, unless a hand holds nothing else.
- Follow suit if you can; the highest card of the suit led wins. There are no trumps.
- Hearts can't be led until a heart has been played, unless a hand holds only hearts.
- Each heart is 1 point and the queen of spades is 13. Taking all 26 shoots the moon: everyone else takes 26 instead.
- When a hand ends with someone at 100 or more (50 in a short game), the lowest score wins. A tie for lowest plays on.

## Code
- `scripts/rules.gd` holds the pure rules and scoring. `scripts/ai.gd` holds the pure computer passing and play, with a reason code for each choice. `scripts/hand_log.gd` records the hand and holds the reasons in words; `scripts/save_check.gd` checks a save before it is used.
- `scripts/main.gd`: state, save and resume, undo, hints and the coach.
- `scripts/hud.gd`: header, score plaques, seat chips, pass arrow, hearts badge and action row.
- `scripts/table.gd`: card layout and trick animations.
- `scripts/sheets.gd`: the "?" help, menu, languages, last trick, hand and win sheets. `scripts/review.gd`: how the hand was played.
- `scripts/marks.gd`: suits and icons as shapes. `scripts/language.gd`: the language switch. `scripts/qa_hooks.gd`: states for captures and tests.
- `scripts/pips.gd`: the drawn haul of hearts and the queen.
- `scripts/kit/` is the vendored Parlor kit. Fonts: Fraunces + Figtree (OFL).

## Languages
- Every player-visible string is in `i18n/ui/en.json` (the English master, keyed by its English text; no context keys are needed yet). `scripts/i18n.gd` looks strings up with `I18n.t()`.
- `python3 tools/i18n_build.py --scan` checks that every `I18n.t("...")` literal has a key; `python3 tools/i18n_build.py` validates each `i18n/ui/<locale>.json` and rebuilds `i18n/strings.csv` and the `locale/translations` list in `project.godot`. Then run `--import` in Godot.
- Menu → Language lists "Device language" and each shipped language in its own name (only languages with a shipped table are offered). Picking one rebuilds the screen in place and keeps the hand.
- Chinese uses bundled Noto Sans SC/TC subsets (`tools/make_cjk_fonts.py`, SIL OFL, `fonts/OFL-NotoSansCJK.txt`).
- 76 languages: English and 75 machine drafts, native review pending.

## Run
```bash
godot --headless --path games/hearts-table --editor --import --quit
bash tools/run_game_tests.sh games/hearts-table
godot --path games/hearts-table
```

## Validation limits
The tests cover the rules; the computer's choices and the truth of every reason (`test_reasons`); the moon guard by simulation; whole games through the real scene; passing, undo, save and resume, saves from 1.0.1; the hand review and practice; help, text budget, contrast, 16 px text, safe area, seven window sizes, a tap sweep; and every language on the main screens.

Real-device QA, age fit with adults 40+, search demand and retention are unverified.
