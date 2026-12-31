# Turncoat Shogi

Shogi (Japanese chess) for people who like chess and do not read Japanese. Store name **Turncoat Shogi: Japanese Chess**, `com.streamentry.turncoatshogi`. Idea IR-025. Design, rules and code contracts: [DESIGN.md](DESIGN.md).

1.0.0 (1) is in review at Apple; no Google Play record yet. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Pieces are small wool coats with a picture and their moves stitched round the edge. Letters and Japanese characters are in the menu.
- Two tables: 5x5 (minishogi) and 9x9 (standard shogi). Four computer players, or two people on one phone, with a head start of a bishop, a rook or both.
- 60 small knots on 5x5: checkmate in one, two or three moves, exactly one first move works, each of your moves gives check.
- Check is drawn as a line; at checkmate every escape square shows what covers it. Refused moves say why. Hint, undo, resume, backup as text.
- 36 languages in the game; all but English are machine drafts, native review pending.

## Rules in short
Standard shogi and minishogi, with drops, promotion, no second unpromoted pawn on a file, no pawn drop that gives checkmate. Fourfold repetition is a draw, or a loss for a side that gave check with every move. 500 moves is a draw. No entering-king rule.

## Run and test
```bash
Godot --path games/turncoat-shogi                      # Godot 4.7.2
tools/run_game_tests.sh games/turncoat-shogi           # all tests, one after another, as in CI
games/turncoat-shogi/tests/run_parallel.sh             # the same tests side by side
python3 games/turncoat-shogi/tools/verify_problems.py  # proves the 60 knots with separate code (needs cc)
python3 games/turncoat-shogi/tools/i18n_build.py       # checks and builds the language table
```

`tools/make_problems.py` with `tools/knots.c` made the knots. Art: [art/README.md](art/README.md). Fonts are SIL OFL, licences in `fonts/`.
