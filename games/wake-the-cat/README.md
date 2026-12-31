# Wake the Cat

Mirrors, a beam of sunlight and a cat that is still asleep. Store name **Wake the Cat: Mirror Puzzle**, `com.streamentry.wakethecat`. Idea IR-085. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- 180 rooms in six parts of a house. Put and turn up to five mirrors until the light reaches the cats and flowers and not the baby.
- Every room has exactly one answer and needs every mirror. All rooms are open from the start.
- A hint in three steps: where to look, the square, the mirror. Undo; every room stays as it was left.
- No clock, no coins, no ads.
- Larger text, high contrast, reduce motion, sunlight and moonlight, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/wake-the-cat                   # Godot 4.7.2
tools/run_game_tests.sh games/wake-the-cat        # all tests, one after another, as in CI
games/wake-the-cat/tests/run_parallel.sh          # the same tests side by side
games/wake-the-cat/tools/rooms/make_rooms.sh      # makes data/rooms.json again, the same rooms (30 s, needs clang++)
python3 games/wake-the-cat/tools/i18n_build.py    # checks and builds the language table
python3 games/wake-the-cat/art/pictures.py        # paints the icon
```

## Making the content
Everything on the screen is drawn by code (`scripts/art.gd`). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`.
