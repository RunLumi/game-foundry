# Prop & Cop

Solo whist in a railway carriage, against Winnie, Arthur and Ted. Store name **Solo Whist: Prop & Cop**, `com.streamentry.propandcop`. Idea IR-153. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- All bids of solo whist, drawn as railway tickets: prop and cop, solo, misère, abundance, open misère, all thirteen. One person, three computer players.
- The others know their own cards, the bids and what was played, nothing else.
- Each card of a trick lies under the name of its player.
- A hint with its reason; cards and bids can be taken back; the last trick can be seen again.
- A score sheet with contracts made and what was dealt to whom.
- No clock, no coins, no betting; the hand is saved after every bid and card.
- Larger text, high contrast, reduce motion, two or four card colours, day and night, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/prop-and-cop                   # Godot 4.7.2
tools/run_game_tests.sh games/prop-and-cop        # all tests, one after another, as in CI
games/prop-and-cop/tests/run_parallel.sh          # the same tests side by side
Godot --headless --path games/prop-and-cop --script res://tools/measure.gd -- 100000 45 16   # how the four bid and play
Godot --path games/prop-and-cop --script res://tools/shots.gd -- /tmp 375 812 mid night+hint # captures
python3 games/prop-and-cop/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Court figures and icon: [art/README.md](art/README.md). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Everything else on the screen is drawn by code (`scripts/cards.gd`, `window_view.gd`, `table_view.gd`, `ticket.gd`).
