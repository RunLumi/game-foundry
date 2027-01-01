# Every Field Once

Country Road, the pencil loop puzzle, as a parish seen from the air: lay the one lane that calls at every field once and comes home. Store name **Every Field Once: Road Puzzle**, `com.streamentry.everyfieldonce`. Idea IR-113. Brief, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Not signed, not uploaded, not submitted: built on the Windows PC, and signing and the stores need a Mac. Age fit not validated; demand not validated; nobody in the audience has played it.

## What it is
- 180 field maps in six parishes of thirty, from 4 by 4 to 7 by 8 squares. Every map has exactly one road and falls to reasoning; `tests/test_rules.gd` proves that again for all 180.
- The four rules: one closed road that never forks or crosses itself; it goes into every field once and out once; a milestone says how many squares of its field the road passes through (none: any number, at least one); two squares facing each other across a hedge are never both empty.
- Drag from square to square to lay the road; drag back along a stretch, or tap it between two squares, to lift it (a tap on the middle of a square chooses the square). Or tap a square and then one beside it. Every square is also a button with a spoken name, for keys and screen readers.
- Nothing is refused. A fork, a field called at more than once, a milestone passed and a ring closed too early are marked on the map and said in the one status line. When the whole road is one closed ring and still not the answer, the line says which rule it breaks.
- A hint first shows a stretch and says why it must be there, in one sentence taken from the reasoning in `scripts/rules.gd`; asked again, it lays the stretch, and the road then counts as finished with help. A stretch that is not part of the road is shown first and, asked again, lifted. The "?" page repeats the place and the reason of the last hint.
- Undo (300 steps), start again (undo brings the road back, except after a finished road). A map counts as finished only while its stored road is a finished road: start a finished map again and it is a map to do again, on the parish map too. Every map stays as it was left. All maps are open from the start.
- When the road closes, a cart drives once round it and the fields brighten (not with Reduce motion).
- No clock, no mistake limit, no coins, no ads.
- Larger text, high contrast, reduce motion, day and moonlight, sound and vibration switches, backup as text. 36 languages; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/every-field-once                       # Godot 4.7.2
tools/run_game_tests.sh games/every-field-once            # all tests, one after another, as in CI
games/every-field-once/tests/run_parallel.sh              # the same tests at the same time
python3 games/every-field-once/tools/make_fields.py --check   # proves data/fields.json again, writes nothing
python3 games/every-field-once/tools/i18n_extract.py      # strings in the scripts against i18n/ui/en.json (--write adds them)
python3 games/every-field-once/tools/i18n_build.py        # checks every language file and builds i18n/strings.csv
Godot --path games/every-field-once --script res://art/pictures.gd   # paints the icon (windowed, not headless)
```
On the Windows PC: `bash .ssd/launch-tools/wintests.sh games/every-field-once` from the repo root (Godot keeps `user://` under `APPDATA` there), `python` for `python3`, and `PYTHONUTF8=1`.

## Words and languages
English lives in `i18n/ui/en.json` (key = the English text). A translation is `i18n/ui/<godot-locale>.json` with the same keys; `tools/i18n_build.py` checks the files (placeholders, `{context}` in the return nudges, length) and writes `i18n/strings.csv` and the translation list in `project.godot`. The locales the game expects are the 36 of `scripts/i18n.gd`: en, ar, bg, ca, cs, da, de, el, es, es_MX, fi, fr, fr_CA, he, hi, hr, hu, id, it, ja, ko, ms, nb, nl, pl, pt, pt_BR, ro, ru, sk, sv, th, tr, uk, zh_Hans, zh_Hant. No Vietnamese. `tests/test_locales*.gd` fail for any language whose file lacks a string, has one English no longer has, or was not built.

## Fonts and licences
- Titles: **Alegreya** (variable, SIL OFL 1.1, `fonts/OFL-Alegreya.txt`). Text and numbers: **Sofia Sans** (variable, SIL OFL 1.1, `fonts/OFL-SofiaSans.txt`). No other game in the repo uses these two together (checked by the font file names in `games/*/scripts`).
- Chinese: `tools/make_cjk_fonts.py` cuts Noto Sans SC and TC (SIL OFL 1.1, `fonts/OFL-NotoSansCJK.txt`) down to the characters of `i18n/ui/zh_Hans.json` and `zh_Hant.json`. Rerun it after changing those two files. Other scripts (Arabic, Hebrew, Thai, Devanagari, Japanese, Korean) come from the device through `I18n.attach_fallbacks`.
- Sounds: CC0, `assets/sfx/CREDITS.txt`.

## Making the content
Everything on the screen is drawn by code: the land, hedges, lane, milestones and marks by `scripts/field_map.gd`, which also draws the pieces of land on the help page and the icon (`art/pictures.gd`, the day colours of `scripts/palette.gd`). No picture was generated. Maps: `tools/make_fields.py`. The kits in `scripts/kit`, `scripts/telemetry`, `scripts/foundry` and `addons` are vendored by `tools/sync_parlor_kit.py`, `tools/sync_foundry_telemetry.py` and `tools/sync_foundry_kit.py --review`.

## Not verified
- Players: nobody has played it. How hard the later parishes feel, and whether a drag on a 7 by 8 map is comfortable for a thumb: unknown. The smallest square measured by `tests/test_fit.gd` is 44.4 pt on a phone 320 points wide.
- Phone, tablet or simulator: not run on any. Touch was simulated with mouse events. The signed iOS and Android packages were built but never run. VoiceOver and TalkBack: not tried; the spoken names are tested as text only.
- Languages: the 35 translations are machine drafts that no native speaker has read.
- App Store: in review since 2027-01-02, not live. Google Play: not started, signed bundle ready. Current state: `publishing_status.json`.
- Return reminders: written and tested, not shipped (no native notification bridge in this build); the lines have not been read by a person.
- Usage statistics: the kit is wired and its switch and privacy link are on the settings sheet; the store packages have the configuration, a build without `telemetry.cfg` sends nothing. The switch has not been seen on a device.
- Search volume for "loop logic puzzle" and "country road puzzle": unknown.
