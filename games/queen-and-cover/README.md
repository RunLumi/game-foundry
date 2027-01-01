# Queen & Cover

Carrom on a powdered board in an old corner cafe: against Nilu, Homi or Tara, for two on one phone, or alone. Store name **Carrom Offline: Queen & Cover**, `com.streamentry.queenandcover`. Idea IR-180. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Slide the striker, aim by touch or half a degree at a time, set the strength, tap Shoot. The same stroke can be repeated exactly.
- Every stroke leaves its lines in the powder; strokes can be taken back and the lines stay.
- An aiming line (long, short or none) and a hint that says what its stroke will do.
- The queen and her cover, fouls, points; rules drawn in the help. A match is one board, 12 or 25 points.
- Three regulars of measured strength, two players on one phone with a board that turns round, or alone for the fewest strokes.
- No clock, no coins, nothing to buy; the board is saved after every stroke.
- Larger text, high contrast, reduce motion, day and evening, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/queen-and-cover                   # Godot 4.7.2
tools/run_game_tests.sh games/queen-and-cover        # all tests, one after another, as in CI
games/queen-and-cover/tests/run_parallel.sh          # the same tests side by side
Godot --headless --path games/queen-and-cover --script res://tools/measure.gd -- 1 40 homi nilu    # how strong the regulars are
Godot --path games/queen-and-cover --script res://tools/shots.gd -- /tmp 375 812 mid night+hint  # captures
python3 games/queen-and-cover/tools/i18n_build.py    # checks and builds the language table
```
Keys on a computer: A and D slide the striker, Q and E turn the line, H is the hint.

## Making the content
Pictures: [art/README.md](art/README.md). Sounds: `tools/make_sounds.py`. Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`).
