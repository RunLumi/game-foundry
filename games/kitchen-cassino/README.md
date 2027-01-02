# Kitchen Table Cassino

The fishing card game Cassino for one person against one computer player. Godot 4.7.2,
GDScript, portrait. Rules, engine API and screen requirements: [docs/CONTRACT.md](docs/CONTRACT.md).
Identity: [DESIGN.md](DESIGN.md). Demand and age fit are not validated.

## Where things are

| Files in `scripts/` | What they do |
| --- | --- |
| `rules.gd`, `deal.gd`, `seat_view.gd`, `ai.gd`, `hint.gd`, `tally.gd` | The engine: pure functions, no scene |
| `game.gd`, `keeper.gd` | The game to 21, the hand in play and the save file (replayed from `{seed, dealer, options, log}`) |
| `main.gd`, `screen.gd` | One place on screen at a time; the drawer and recipe card lie over it |
| `kitchen_home.gd` | The table: three place settings, the deck, receipt pad, recipe card, enamel mug |
| `kitchen_play.gd`, `felt_layout.gd` | A hand in play and where the table cards lie |
| `receipt.gd`, `opened_pack.gd`, `score_pad.gd` | End of hand, the pack card by card, score and counts |
| `recipe_card.gd`, `drawer.gd` | Help (turned over one face at a time) and settings |
| `build_peek.gd` | A tapped build's cards, large, on the slip |
| `card_art.gd`, `card_view.gd`, `build_view.gd`, `peg.gd` | The printed deck and the pegged builds, all drawn in code |
| `words.gd`, `i18n.gd` | Phrases that depend on the game; languages |
| `nudges.gd` | Return notes. Nothing is scheduled: there is no notification bridge |
| `qa_states.gd` | States for screen captures |

`scripts/kit`, `scripts/foundry`, `scripts/telemetry` and `addons/foundry_review` are vendored:
change them in `shared/` and sync.

## Tests

```
GODOT=<godot 4.7.2> bash tools/run_game_tests.sh games/kitchen-cassino     # from the repo root
```

The screen tests share `tests/base.gd`, which fails a test on any engine error.
`tests/test_live.gd` runs with timers and tweens on; the others skip the waits.
`tests/test_double_tap.gd` presses with real input events: after anything new appears,
`main.gd` drops presses for a moment (`hold()`), and no way back lies on a move button.

## Screens

`tools/qa_shot.gd` (run windowed from the repo root) with one of the modes `home`, `deal`,
`play`, `build`, `sweep`, `receipt`, `pack`, `help`, `settings`, `large`; also `pad`, `why`
and `crowd` (a table fuller than play makes it). Every state except `crowd` is reached by
playing real hands from fixed numbers, and none is saved.

## Strings and art

```
python tools/i18n_extract.py    # scripts -> i18n/ui/en.json
python tools/i18n_build.py      # i18n/ui/*.json -> i18n/strings.csv and project.godot
python art/make_icon.py         # icon.png, icon_fg.png, icon_bg.png (needs Pillow)
```

36 languages are built (English and 35 machine drafts, native review pending; no Vietnamese).
Chinese uses the bundled subsets: rerun `python tools/make_cjk_fonts.py --sc ... --tc ...` after
changing the Chinese text.

## Not in this version

No multiplayer, one computer player, no reminders. App Store banners are not made yet. The store
listing is in `docs/store/`, the screenshots in `store/assets/kitchen-cassino/v1/`, and the store
state in `publishing_status.json`.
