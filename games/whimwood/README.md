# Whimwood

Wooden jigsaws the old way. 24 paintings, each sawn anew every time you open it, with pieces in the shape of birds, keys, teapots and snails. Store name **Whimwood: Wooden Jigsaws**, `com.streamentry.whimwood`. Idea IR-043. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- 23, 40 or 54 pieces. Tap a piece and its place, or drag it. A piece that does not belong goes back to its drawer.
- Five drawers: rim pieces, figures, and the rest from light to dark. Every loose piece is in exactly one.
- Hint marks a place, and pressed again sets the piece. The menu can show the cut lines or a faint picture, or hide the lid.
- Unfinished pictures are kept, each with its own cut. Nothing is locked.
- Larger text, high contrast, reduce motion, day and dusk, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/whimwood                   # Godot 4.7.2
tools/run_game_tests.sh games/whimwood        # all tests, one after another, as in CI
games/whimwood/tests/run_parallel.sh          # the same tests side by side
Godot --headless --path games/whimwood --script res://tools/measure_cuts.gd   # how long a cut takes
python3 games/whimwood/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Paintings: [art/README.md](art/README.md), then `tools/make_gallery.py` and `tools/set_imports.py`. Figures: `tools/make_figures.gd`. Fonts: `tools/make_fonts.py`, `tools/make_cjk_fonts.py` (all SIL OFL, licences in `fonts/`).
