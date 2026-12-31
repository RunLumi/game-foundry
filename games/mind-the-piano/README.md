# Mind the Piano

A sliding-block puzzle of the Klotski kind, drawn as a floor plan: slide the furniture until the black grand piano can leave by the door. Each cleared room prints and plays the next phrase of a public-domain piano piece. Store name **Mind the Piano: Slide Puzzle**, `com.streamentry.mindthepiano`. Idea IR-030. Design, rules and code contracts: [DESIGN.md](DESIGN.md).

1.0.0 (1). Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- 60 rooms in six chapters, least moves from 3 to 90; pillars, corner sofas and long pieces arrive one at a time. Any order.
- A hint knows the exact least number of moves to the door from every position that can be reached (`data/rooms.bin`): first press the number, second press the next move. It never moves anything.
- Tap (straight there, or choose a dot) or drag, round corners too. Unlimited undo. No dead ends, timer, move limit or stars.
- Six pieces of music, ten phrases each; the list of rooms is the sheet music.
- Resume, backup as text, larger text, high contrast, reduce motion, day and dusk. 36 languages in the game; all but English are machine drafts, native review pending.

## Rules in short
Pieces slide on whole squares, never turn, never jump. One piece slid any distance is one move. The room is cleared when the piano stands at the door.

## Run and test
```bash
Godot --path games/mind-the-piano                      # Godot 4.7.2
tools/run_game_tests.sh games/mind-the-piano           # all tests, one after another, as in CI
games/mind-the-piano/tests/run_parallel.sh             # the same tests side by side
python3 games/mind-the-piano/tools/verify_rooms.py     # proves the 60 rooms with separate code
python3 games/mind-the-piano/tools/i18n_build.py       # checks and builds the language table
```

## Making the content
- Rooms: `clang -O3 -o rooms tools/rooms.c`, then `./rooms <chapter> <seed> <seconds> > c<chapter>.<seed>.jsonl` for each chapter, `tools/make_rooms.py <folder>`, `tools/make_table.py ./rooms`. The search stops by the clock, so a rerun finds other rooms; the sixty in `data/rooms.json` are the shipped ones.
- Music: `tools/score_source.py` holds the notes; `tools/make_music.py` (numpy, ffmpeg with libmp3lame) synthesises the piano and writes `data/score.json` and `assets/music/`.
- Art: furniture is drawn in `scripts/furniture.gd`; icon and header in [art/README.md](art/README.md). Fonts are SIL OFL, licences in `fonts/`.
