# Lacquer River

Xiangqi (Chinese chess) for people who like chess and may not read Chinese. Store name **Lacquer River: Chinese Chess**, `com.streamentry.lacquerriver`. Idea IR-026. Design, rules and code contracts: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build until the store state in `store/release-status.csv` says otherwise. Age fit not validated; demand not validated.

## What it is
- Lacquer discs with pictures: helmet, fan, elephant, horse, wheel, cannon, spear and shield. Letters and Chinese characters are in the menu. Yours have eight petals, theirs two rings.
- What is in the way is drawn: the horse's leg, the elephant's eye, the piece a cannon jumps. Refused moves say why.
- Taken pieces drift in the river. Check is drawn as a line; at checkmate every escape point shows what covers it.
- Four computer players, or two people on one phone, with a head start of a horse, a rook or both.
- 60 crossings: small endings with checkmate in one, two or three moves; exactly one first move works; each of your moves gives check.
- Hint, undo, resume, backup as text. 37 languages in the game; all but English are machine drafts, native review pending.

## Rules in short
Standard xiangqi, with facing generals. No legal move loses. The same position three times is a draw, or a loss for the only side that gave check with every move. 60 moves by each side without a capture, or 400 moves in all, is a draw. Chasing a piece for ever is not judged.

## Run and test
```bash
Godot --path games/lacquer-river                      # Godot 4.7.2
tools/run_game_tests.sh games/lacquer-river           # all tests, one after another, as in CI
games/lacquer-river/tests/run_parallel.sh             # the same tests side by side
python3 games/lacquer-river/tools/verify_problems.py  # proves the 60 crossings with separate code
python3 games/lacquer-river/tools/i18n_build.py       # checks and builds the language table
```

`tools/make_problems.py` with `tools/crossings.c` made the crossings. Art: [art/README.md](art/README.md). Fonts are SIL OFL, licences in `fonts/`.
