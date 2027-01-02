# Chalk Sixty-Six

Austrian Schnapsen for one person against the computer, scored in chalk on a slate. Store name **Chalk Sixty-Six: Schnapsen**; on the phone **Chalk Sixty-Six**; `com.streamentry.chalksixtysix`; queue rank 90, idea IR-170. Design, brief and rivals: [DESIGN.md](DESIGN.md). The agreement the agents built from: [docs/CONTRACT.md](docs/CONTRACT.md). Rules as built, sources, and how strong the computer players are: [docs/RULES-NOTES.md](docs/RULES-NOTES.md).

1.0.0 (1). Engineering build. Not submitted to any store. Demand not validated; age fit not validated. **Nothing here was run on a phone or a tablet**: headless tests and windowed captures on a Windows desktop.

## What it is

- A Bummerl: hands of Schnapsen (20 cards, first to 66) until one side has counted down from 7 to 0. The loser gets a chalk dot, two for a Schneider.
- The first launch opens straight into a dealt hand with a three-line coach. A tap lifts a card, a second tap or a flick plays it.
- Marriages (20, in trumps 40), the trump jack swap, closing the talon (drag the trump card onto the pack, or tap and confirm), calling 66.
- **The sealed pack.** The seed (the "shuffle number") comes from the operating system when a hand starts; the hand is saved before a card is shown; before the first card the table shows a fingerprint of the shuffled pack, and the slate keeps it for the whole hand. At every load the saved hand is dealt again from its shuffle number and replayed through the rules: a file in which a card or a number was changed is not played on. After a hand, "Open the pack" shows all twenty cards in the order they lay, where each went, the fingerprint and the shuffle number. How to recompute both: "The sealed pack, exactly" below.
- **The tally.** What each side was dealt in its first five cards, counted since install. Plain counts.
- Three computer players by name: Poldi, Resi, Franz. They are handed only what their seat has seen.
- A hint that marks a move; its reason, in one sentence the engine has checked, is on the "?" sheet.
- House rules on the slate: "Count my points for me" (off: you call 66 yourself; a wrong call loses the hand, and a 66 nobody calls counts for nothing: the last trick then wins 1, and a closer who did not call has failed) and four-colour suits. The computer's points are always counted for it. A newly chosen computer player sits down with the next deal.
- The trump suit stays in the header for the whole hand; the pack wears the number of cards left; the note names the computer's card and your own draw, and is a polite live region for screen readers (not tried on a device).
- Settings: sound, vibration, larger text, high contrast, four-colour suits, reduce motion, one-tap play, language, privacy policy, terms.
- No ads, no account, no coins. Plays offline. Saved after every move; a damaged save falls back to the backup, then to a clean slate.
- Usage statistics are sent only by store builds that carry the telemetry settings file, and only those show the switch for it. This build carries none.
- **No notification is sent by this build** and no reminder setting is shown: there is no native notification bridge. The note lines (five kinds, 20 lines each, no numbers, no invented people) and their rules are in the code and tested for a later build. No person has read the lines yet.
- 36 languages (321 strings): English, and 35 machine drafts that no native speaker has read. No Vietnamese.

## Run and test

Godot 4.7.2, GDScript, GL Compatibility. Paths from the repository root.

Mac:
```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/chalk-sixty-six                        # play
tools/run_game_tests.sh games/chalk-sixty-six          # every test, in order
S=$(mktemp -d); HOME=$S $G --path games/chalk-sixty-six --script $PWD/tools/qa_shot.gd -- $S/mid.png mid 667 375   # a capture
```

Windows (Git Bash; Python is `python`, set `PYTHONUTF8=1`; Godot keeps `user://` under `APPDATA`, which the wrappers redirect):
```bash
G=C:/Users/<you>/.../Godot_v4.7.2-stable_win64_console.exe
"$G" --path games/chalk-sixty-six
bash <launch-tools>/wintests.sh games/chalk-sixty-six               # wraps tools/run_game_tests.sh
bash <launch-tools>/shot.sh games/chalk-sixty-six out.png mid 667 375
```

A single test: `"$G" --headless --path games/chalk-sixty-six --script res://tests/test_flow.gd` (with a throwaway `HOME` or `APPDATA`). After changing `i18n/`, import once: `"$G" --headless --path games/chalk-sixty-six --editor --import --quit`.

Capture and QA states (`main.qa_mode`): `coach`, `first`, `mid`, `marriage`, `marriage40` (king and queen of trumps on offer), `closed`, `result`, `pack`, `tally`, `home`, `settings`, `languages`, `help`, `large`, `contrast`, `four`, and four that first play hands of a Bummerl with the hint's own moves: `home_mid` (the slate with a score that has moved, chalk dots and "Open the pack"), `pack_mid` (the opened pack of the last hand), `tally_many` (the tally with the 1,000 deals of the seeds 1 to 1000 added) and `large_home` (the slate with larger text); `launch` is a first start. `tests/test_capture_states.gd` holds these states to what the store captions say. The canvas is 375 wide, so a 414 x 896 phone shows what `mid 811 375` captures, enlarged. `tools/card_sheet.gd` puts every face and the back on one sheet (`-- out.png 150`, windowed).

## Tests (`tests/`, each prints `checks=N failures=M`)

| File | What it holds the game to |
| --- | --- |
| `test_rules`, `test_deal`, `test_ai`, `test_hint` | the rules engine, the sealed pack, the computer players, the hint's reasons (rules agent; see RULES-NOTES) |
| `test_scene` | first launch into a hand, the coach, two taps and one tap, a refused card, marriage, closing, the hint |
| `test_flow` | two whole Bummerls through the real scene with taps, result, opened pack, tally, chalk dots, kill and resume, each computer player, the wipe question |
| `test_save` | exact round trip, kill and resume, a hand counted once, six kinds of damaged file, nine kinds of impossible hand, 54 kinds of file edited by hand (wrong types, moved cards, changed numbers, a wrong fingerprint): none crashes a screen, none is played on; more than 2,000 played positions pass the check and each fails with two cards exchanged; the sentence about the pack stands only over a checked pack |
| `test_table_talk` | the fingerprint on the table before any card is face up and already in the save file; the trump mark with the talon open, closed and used up; the number on the pack; the card points off the header; cards named in the note; the live region; spoken names; the result after the "?" sheet is closed; a new player across from the next deal; no callback holding a freed control; the watchdog's time |
| `test_capture_states` | the states the store pictures are taken from show what their captions say; all twenty cards of the opened pack on one screen |
| `test_card_deck` | twenty distinct faces and the back, names, the ten's pips, four colours, the fan's indices inside the safe frame |
| `test_help_sheet` | the "?" button, three steps, a key for every mark, Why?, one tap to close, focus back; every hint reason makes a whole sentence |
| `test_words` | the text budget of the play screen |
| `test_contrast`, `test_text_size`, `test_safe_area`, `test_ui_sweep`, `test_fit` | the shared gates, here run over every screen: 4.5:1 and 7:1, 16 px, notch and home indicator, six window sizes with larger text, 3,000 random taps, nothing past an edge at 375x667 and 414x896 |
| `test_nudge_rules` | five note banks of 20 lines: no number, nothing to fill in, no invented person or activity, each kind earned by exactly its state; 30 simulated days |
| `test_locales` | 36 tables, marks, fit in every language, the picker, no Vietnamese |
| `test_release_config`, `test_menu_links`, `test_apple_net` | ids, version, statistics wiring, privacy answers, legal links, no claim the build does not keep |

`tests/harness.gd` is what the screen tests share. It also listens to the engine's own error log (`OS.add_logger`): a screen test fails if the engine reported any error while it ran, and its watchdog reads `watchdog_s` every second, so a test can ask for more time at the start of `run()`.

## The sealed pack, exactly

Everything needed to recompute a hand's pack and its fingerprint from the shuffle number that "Open the pack" shows. `python games/chalk-sixty-six/tools/check_pack.py <shuffle number>` does it without the game (Python's own integers and `hashlib`); `--self-test` compares it with the values pinned in `tests/test_deal.gd`.

- **Cards** are numbered 0 to 19: `suit * 5 + rank`, suits hearts 0, diamonds 1, spades 2, clubs 3, ranks jack 0, queen 1, king 2, ten 3, ace 4.
- **Shuffle** (`scripts/deal.gd`, `shuffle`): start with the cards in the order 0, 1, ... 19 at places 1 to 20. Let `z` be the shuffle number as an unsigned 64-bit value. For `i` from 19 down to 1 (places 20 down to 2): `n = i + 1`; repeat `z = z + 0x9E3779B97F4A7C15` (mod 2^64), `r` = the top 32 bits of SplitMix64(`z`), until `r < floor(2^32 / n) * n`; then swap the cards at index `i` and index `r mod n`. SplitMix64(`z`): `z = (z xor (z >> 30)) * 0xBF58476D1CE4E5B9`; `z = (z xor (z >> 27)) * 0x94D049BB133111EB`; result `z xor (z >> 31)`, all mod 2^64 with logical shifts. This is a Fisher-Yates shuffle in which every index is equally likely.
- **Deal** (`layout`): places 1 to 3 to the non-dealer, 4 to 6 to the dealer, 7 turned up as trump, 8 and 9 to the non-dealer, 10 and 11 to the dealer, 12 to 20 the talon in the order it is drawn.
- **Fingerprint** (`fingerprint`): the first 8 hex characters (lower case) of SHA-256 over the ASCII text `<shuffle number in decimal>:<c1>,<c2>,...,<c20>`, the twenty card numbers in pack order. Example: shuffle number 66 gives the order 18,14,10,1,11,7,8,13,3,2,5,16,9,0,15,12,19,6,4,17 and the fingerprint `43e14767`.
- **What it shows and what it does not.** The fingerprint is on the table before the first card and is saved with the hand, so the pack cannot be exchanged afterwards without the eight characters changing. It does not prove how the shuffle number was chosen (it comes from the operating system's random source, 64 bits), and eight hex characters are 32 bits: enough to notice a changed pack, not a cryptographic commitment. schnapsen.at publishes a fingerprint of its own; this game does not claim to be ahead of it. The words "provably fair", "certified" and "guaranteed" are not used anywhere.

## Making the content

- Everything on screen is drawn by code: the deck (`scripts/deck_art.gd`), the marks (`scripts/glyph.gd`), wood and slate (`scripts/chalk.gd`).
- Icon: `python art/make_icon.py` (Pillow) writes `icon.png`, `icon_fg.png`, `icon_bg.png`.
- Text: `python tools/i18n_extract.py --write` (in the game's folder: `python games/chalk-sixty-six/tools/i18n_extract.py --write` from the root) collects the strings from the scripts into `i18n/ui/en.json` and gives the other language files the keys they lack, in English, and drops keys that no script shows any more; then, from the repository root, `python tools/sync_foundry_telemetry.py chalk-sixty-six` fills in the statistics kit's strings; then `python games/chalk-sixty-six/tools/i18n_build.py` checks every table (same `%d`/`%s` marks in the same order, same marks in braces, same line breaks) and builds `i18n/strings.csv`; then import once (`Godot --headless --path games/chalk-sixty-six --editor --import --quit`). The English master holds 321 strings. Not to be translated: the names Poldi, Resi, Franz, and the words Bummerl and Schneider; `0x9E3779B97F4A7C15`, SplitMix64 and SHA-256 in the help paragraph stay as they are. A new language is a new file in `i18n/ui/`, its code in `LOCALES` (extract tool) and its line in `LANGS` (`scripts/i18n.gd`).
- Fonts: Caveat and Source Sans 3, both SIL OFL, licences in `fonts/`; sources and checksums in DESIGN.md. Chinese subsets (`fonts/NotoSansSC-Chalk.ttf`, `NotoSansTC-Chalk.ttf`) are to be built after the translations.
- Sounds: the kit's six CC0 clips, credits in `assets/sfx/CREDITS.txt`.
- Vendored, never edited here: `scripts/kit/` (`python tools/sync_parlor_kit.py chalk-sixty-six`), `scripts/telemetry/` and `addons/foundry_apple_net/` (`python tools/sync_foundry_telemetry.py chalk-sixty-six`), `scripts/foundry/` and `addons/foundry_review/` (`python tools/sync_foundry_kit.py --review chalk-sixty-six`). Do not run `tools/store_catalog/site.py` from a game task: any call rebuilds the site.
