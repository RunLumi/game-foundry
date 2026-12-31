# Sixgate

Ludo in a walled garden courtyard. Roll the die, leave your yard on a six, send the others back and bring your tokens home. One person against one to three computer players, or two to four people on one phone. Offline, no ads, no coins, no timer, no account.

**Demand not validated; age fit not validated.** Not submitted to any store. Brief, rules and rivals: `DESIGN.md` and `docs/discovery.json`.

## Brief
- **Player:** an adult of 40 or older who knows Ludo from a real board.
- **Job:** a whole game on a phone, alone or with family beside them, without ads, coins or an account.
- **Search phrase:** "ludo offline no ads" (US, en-US). Volume: unknown.
- **Rivals read on 2026-12-31** (listings only, nothing installed): [Ludo King](https://apps.apple.com/us/app/ludo-king/id993090598), [Ludo Club](https://apps.apple.com/us/app/ludo-club-fun-dice-board-game/id1267900294), [Ludo STAR](https://apps.apple.com/us/app/ludo-star/id1198143062), [Classic Ludo Offline & Online](https://apps.apple.com/us/app/classic-ludo-offline-online/id630720558), [Ludo Offline: Dice Board Game](https://apps.apple.com/us/app/ludo-offline-dice-board-game/id1644845652).
- **Their recurring complaint:** "the dice are rigged", in all six apps whose recent low reviews were read (77 reviews); then pay-to-win, ads during a game, crashes, bots posing as people.
- **Our advantage (hypothesis, not tested with players):** the landing square and its outcome are shown before every move; a dice record per side is one tap away and the generator does not know who rolls; nothing pops up and the computer's pace is a setting.
- **Stop condition:** fewer than 50 first downloads in 60 days after going live.

## Rules as built
- 52 squares round, 5 in each home column, exact roll to get home. Four tokens each, or two in a Quick game.
- A six leaves the yard and rolls again; the third six in a row loses the turn.
- Landing on another side's token sends it to its yard. Start squares and stars are safe.
- Switches: start with one token out (on), blocks (off), move by itself when there is one choice (on).
- First side with every token home wins.
- Undo takes back your last move until the next roll; the die stays the same.

## Layout
- `scripts/rules.gd`: pure rules and the dice (`die_at(seed, i)`). A game is its set-up and its log; `replay()` rebuilds everything.
- `scripts/ai.gd`: Easy, Steady, Sharp and the hint.
- `scripts/main.gd` flow, `board.gd` + `spot.gd` the courtyard and its marks, `die.gd` and `card.gd` the tray, `chip.gd` the sides, `sheets.gd` help/menu/players/result, `help_art.gd` drawn examples and the dice record, `save.gd` saved data and backup, `nudges.gd` reminder triggers and lines (inert), `fit.gd` sizes for short windows and Larger text, `words.gd` the sentences, `qa_stage.gd` staged moments.
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons/foundry_apple_net`, `addons/foundry_review`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_extract.py` (lists strings missing from `en.json`), then `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …` (needs fonttools).
- Icon and store art: `art/README.md`.

## Test
```bash
bash tools/run_game_tests.sh games/sixgate      # one after another, as CI does
games/sixgate/tests/run_parallel.sh             # the same tests at once
```
QA screens for `tools/qa_shot.gd`: `launch, roll, choose, capture, captured, six, blocks, hint, why, two, win, lose, menu, players, help`, with options after `+` (`day`, `dusk`, `large`, `contrast`, a language code), for example `choose+dusk+large`.

## Not in the build
- The native local-notification plugin. The rules are wired and tested; without the plugin nothing is asked or sent and the two reminder switches stay hidden. The reminder lines have not been read by a person.
- Online play, teams, a second die, bonus rolls for captures, playing on for second place, themes.
- An App Store profile id in `export_presets.cfg` (empty until release), a signed build, App Store banners.

## Not checked
Any phone, tablet or simulator; Android; VoiceOver and TalkBack; airplane mode on a device; players of any age; the rivals (read from listings only); native review of 36 translations; a trademark register for the name; the review dialog.
