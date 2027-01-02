# Rooftop Two

Big Two (Big 2, Deuces, Pusoy Dos, Dai Di, Da Lao Er) on a Hong Kong rooftop, against Mei, Bo and Rosa. Store name **Big 2 Offline: Rooftop Two**, `com.streamentry.rooftoptwo`. Idea IR-158. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- One person, three computer players. Every play of a round is a storey of a house with its player's name and cards; a flag on the roof when nobody goes higher.
- Two sets of house rules, drawn in the help: Hong Kong and Manila. A switch for "who passes is out for the round".
- After a hand all cards are laid open, and the same deal can be played again with a neighbour's cards.
- The others know their own cards, what was played and how many cards everybody holds, nothing else.
- A hint with its reason; a button that lifts what can be played, one after another; moves can be taken back.
- A match ends at 15, 30 or 60 points. A score sheet with the twos, aces and fours dealt to whom.
- No clock, no coins, no betting; the hand is saved after every move.
- Larger text, high contrast, reduce motion, two or four card colours, day and night, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/rooftop-two                   # Godot 4.7.2
tools/run_game_tests.sh games/rooftop-two        # all tests, one after another, as in CI
games/rooftop-two/tests/run_parallel.sh          # the same tests side by side
Godot --headless --path games/rooftop-two --script res://tools/measure.gd -- 1 80 24 0       # how strong the players are
Godot --path games/rooftop-two --script res://tools/shots.gd -- /tmp 375 812 mid night+hint  # captures
python3 games/rooftop-two/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Court figures and icon: [art/README.md](art/README.md). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Everything else on the screen is drawn by code (`scripts/cards.gd`, `house_view.gd`, `doors_view.gd`).
