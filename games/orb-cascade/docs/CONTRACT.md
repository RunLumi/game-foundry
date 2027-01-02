# Orb Cascade: Chain Reaction - build contract (launch-factory run 20270103-013150)

This file is the agreement between the agents that build this game. The engine and the screens are written by different agents from this text, not from a sibling game's code.

## Product

- Store name **Orb Cascade: Chain Reaction**. Slug `orb-cascade`. Bundle and package `com.streamentry.orbcascade` (an empty App Store record exists: Apple ID 6855366212). Version 1.0.0, build 1. Godot 4.7.2, GDScript, portrait phone first, tablet supported. `config/name="Orb Cascade"`.
- Queue rank 146 (`docs/portfolio/top-250.csv`, IR-567). **Demand not validated. Age fit not validated.**
- Free, no ads, no purchases, no coins, no account, no online play. Plays fully offline. Only the factory telemetry.
- One person against the computer, two to four people taking turns on one phone, and solo puzzles. Resume at any point.
- Rank 145 (Senet) was passed over: it is a second ancient race game with thrown sticks against the computer and belongs beside our Royal Game of Ur, not in its own listing.

## Brief (read 2027-01-03, US storefronts: Apple's public search and review feeds, Google Play's public pages)

- **User:** an adult 40+ who likes short strategy games. Age fit: unknown.
- **Job:** play a quick game of chain reaction against the computer or a friend at the table, offline, and understand what every move did.
- **Search phrase:** "chain reaction game".
- **Rivals:**
  - Chain Reaction (App Holdings), Google Play: 10M+ downloads, 3.8 from 211K reviews, ads and purchases, updated 2026-12-27. https://play.google.com/store/apps/details?id=com.BuddyMattEnt.ChainReaction
  - Chain Reaction: Online, Google Play: 50K+, 4.1 from 701 reviews, ads, updated 2026-11-01. https://play.google.com/store/apps/details?id=com.enthugames.dominoeffect
  - Critical Mass: Chain Reaction, Google Play: 10K+, 5.0 from 57 reviews, no ads, updated 2025-09-01. https://play.google.com/store/apps/details?id=com.sector7.chain_reaction
  - Atoms GO!, App Store: 79 US ratings, 4.57, updated 2019-10-25. https://apps.apple.com/us/app/id525091191
  - CRx, App Store: 26 US ratings, 4.23, updated 2026-08-30. https://apps.apple.com/us/app/id1495577612
  - On the US App Store no app with these rules showed more than 100 ratings in four searches: demand there looks small.
- **Recurring complaint** (the 20 reviews Play shows first for the leader, 2018 to 2026, one reading): taps land on the wrong square, mostly on its 3D board (about half of them); the new look and new advertisements after updates (about five, November and December 2026); the computer's move is hard to find (one, November 2026); part of the grid is off the screen (one); Back loses the game (one). Small sample.
- **Our measurable advantage (hypothesis until compared in play):**
  1. **A slip places nothing.** The first tap on a well shows what the move would do; the second tap on the same well makes it (a setting turns this off).
  2. **Flat board, big targets.** Every well is at least 44 pt on a 375x667 screen.
  3. **Nothing is missed.** The last move is ringed and the last turn can be watched again, step by step.
  4. **Capacity is drawn, not remembered.** Each well has one channel for each neighbour; it bursts when it holds as many orbs as it has channels, and a well one orb short is marked.
  5. **Puzzles with one answer**, each checked by two independently written programs.
  6. Every move is saved at once; take back; colours always paired with shapes; no ads, no account.
- **Where we lose:** no online play, four players at most (the leader offers eight), no 3D board, fewer board sizes and looks, no ratings.
- **Stop condition:** under 30 installs after 60 days, or a store calls it repetitive: no further work.

## Rules (the common rules of Chain Reaction, also called Atoms)

- A board of `cols` x `rows` wells. Sizes: small 5x6, large 6x8.
- 2 to 4 seats, numbered from 0, taking turns in order.
- A well's capacity is its number of side neighbours: corner 2, edge 3, inner 4.
- On a turn the seat adds one orb to an empty well or to a well it owns.
- A well holding at least as many orbs as its capacity bursts: it loses `capacity` orbs (if none stay it has no owner) and each neighbour gets one orb and becomes the mover's, whatever it was.
- Bursts happen in waves: all wells that are full at the start of a wave burst together; repeat until none is full.
- A seat that has made at least one move and has no orbs left is out and its turns are skipped.
- The game ends the moment only one seat can still play after every seat has moved once. The cascade stops at that moment even if wells are still full (this is also what ends an endless cascade).

## Engine API (owned by the engine agent; pure, no scene, no autoload, no `class_name`, preload by path)

Files in `games/orb-cascade/scripts/`: `rules.gd`, `ai.gd`, `advice.gd`, `puzzles.gd`, `ledger.gd`. Data `games/orb-cascade/data/puzzles.json`. Generator `games/orb-cascade/tools/make_puzzles.py`. Tests in `games/orb-cascade/tests/`: `test_rules.gd`, `test_ai.gd`, `test_advice.gd`, `test_puzzles.gd`, `test_ledger.gd`.

Write the exact signatures as a `## API` doc comment at the top of each file within the first twenty minutes, then keep them stable. Required shape:

- State is a plain Dictionary that survives JSON (read ints back with `int()`): `cols`, `rows`, `players`, `owner` (Array of int, -1 empty, index = row*cols+col), `count` (Array of int), `turn`, `moved` (Array of bool per seat), `winner` (-1 while playing), `moves` (Array of cell indexes played).
- `Rules.SIZES = {"small": Vector2i(5, 6), "large": Vector2i(6, 8)}`
- `Rules.new_game(cols, rows, players) -> Dictionary`
- `Rules.neighbors(cols, rows, cell) -> Array` in the order up, right, down, left (only those on the board); `Rules.capacity(cols, rows, cell) -> int`
- `Rules.legal_moves(state) -> Array` of cells (empty once won)
- `Rules.apply(state, cell) -> {state, waves, out, error}`: does not change its input. `waves` is an Array, one entry per wave, of `{bursts: [cell...], owner: [...], count: [...]}` (the board after that wave) for animation; the board right after the orb is dropped and before the first wave is `{owner, count}` under `drop`. `out` lists seats knocked out by this move. An illegal move returns `error` ("taken", "range", "over") and the state unchanged.
- `Rules.alive(state) -> Array` of seats still in; `Rules.replay(cols, rows, players, moves) -> Dictionary` (or `{}` if any move is illegal); `Rules.is_valid(state) -> bool`.
- `AI.choose(state, level, seed) -> int` for the seat to move. Levels 0 "gentle", 1 "steady", 2 "sharp". Deterministic for the same state, level and seed (bound the search by positions visited, not by the clock). Level 2 looks ahead at least two turns with alpha-beta and answers within 400 ms on this PC on the large board (measure and report the worst case). Every level takes an immediate win. Levels differ measurably: a test plays many seeded games per pairing on the small board, alternating who starts; the stronger level wins more than half by a stated margin (aim: sharp beats steady 65%+, steady beats gentle 75%+). Keep the whole test file under 120 seconds.
- `Advice.preview(state, cell) -> {ok, bursts, taken, wins, ready}`: waves/bursts count, orbs of others turned, whether it wins, whether the tapped well is left one short of full.
- `Advice.threatened(state, seat) -> Array` of the seat's wells that have a neighbour of another seat one orb short of full.
- `Advice.hint(state) -> {cell, reason, n}` using the sharp player. Reasons: `win`, `take` (n orbs turned), `escape` (moves out of a threat: the count of threatened wells falls), `ready` (leaves a well one short that no neighbour threatens), `quiet` (nothing else provable). Each reason must be true; a test checks every kind against the state over many random positions. Never claim "best move".
- `Puzzles`: `load_all() -> Array` of `{id, turns (1 or 2), cols, rows, owner, count, answer}` from `data/puzzles.json`; seat 0 is the player and is to move, seat 1 is the opponent, both have moved. `Puzzles.state_of(puzzle) -> Dictionary` (a valid state). `Puzzles.solves(state, cell, turns) -> bool` (turns 1: the move wins; turns 2: the move does not win at once and every reply leaves a winning move). `Puzzles.defence(state) -> int` (the opponent's reply: one that leaves no win if there is one, otherwise the one leaving the fewest winning moves). `Puzzles.daily_index(date_text, count) -> int`, the same for everyone on the same date, from its own hash (not the game RNG).
- Puzzle data: at least 40 one-turn and 80 two-turn puzzles on the small board (a few on smaller boards such as 4x5 are welcome for the first ones), each with **exactly one** winning first move, two-turn ones with no immediate win, ordered easy to hard, no two alike even after rotating or mirroring. `make_puzzles.py` is an independent Python implementation of the rules (the referee); `test_puzzles.gd` verifies every puzzle again with the GDScript engine.
- `Ledger`: saved data in `user://orb.json`: settings (`larger_text`, `high_contrast`, `reduce_motion`, `sound`, `haptics`, `colours` "auto"/"day"/"night", `speed` 0..2, `one_tap` false, `threats` true, `language`), the current game as `{mode: "computer"|"table"|"puzzle"|"daily", level, cols, rows, players, moves, puzzle_id, first}` (the board is recomputed by replaying the moves, so a doctored file cannot build an impossible board), solved puzzle ids, results per computer level (won, lost), coach done, completed games and distinct local days (for the review gate). Safe fallback to blank on any corrupt or hostile file; never crash; atomic write.

Tests first. `test_rules.gd` plays at least 20,000 random games to the end with invariants (orbs are conserved except that each move adds one; no well is full after a finished cascade unless the game is won; owners and counts agree; the game ends) and compares against a second, independently written referee inside the test. Tests print `... : N checks, 0 failed` style output and exit non-zero on failure; copy `games/chalk-sixty-six/tests/harness.gd` for the runner shape.

## Identity (owned by the screens agent; put the detail in DESIGN.md)

- **Brass wells on a midnight table.** Round wells in a grid, joined to each neighbour by a short brass channel (so a corner shows two, an edge three, the middle four). Orbs are glass marbles. Each seat has a colour **and** a mark inside the orb and on the well rim: seat 0 coral with a solid dot, seat 1 sky blue with a ring, seat 2 gold with a bar, seat 3 violet with a cross. A well one orb short of full is marked (a pulsing rim that stays visible with Reduce motion).
- Two looks: night (midnight and brass) and day (warm ivory and deep brass), following the device by default. Check contrast in both.
- Type: Alegreya for titles, Commissioner for text (both OFL, copy them and their OFL files from a sibling's `fonts/`).
- This must not look like our Cluster Clear (pieces with symbols on a square dark tray), Mancala Shore (rows of pits on a beach) or Reversi Table.
- **Play-first screen:** header with a Home button, a short title ("Against the computer", "Puzzle 12") and a round "?" button (44 px or more); one status line of fixed height; the board; below it the turn (seat mark and name, orbs held by each seat) and buttons Take back, Watch again, Hint. No rule paragraphs on the play screen.
- **Two taps:** first tap on a legal well rings it and shows what would happen (small marks on the wells that would change hands, and in the status line for example "3 wells burst, 5 orbs turn"); second tap places. Tapping elsewhere moves the choice. A tap on another seat's well says so.
- **The cascade is the signature moment:** orbs travel down the channels wave by wave, with a soft click per wave rising in pitch; speed setting calm / steady / quick; Reduce motion shows each wave as a still step. Input is ignored while it plays; a tap can skip to the end.
- The computer's move: a short pause, its well ringed, then the cascade. The ring stays until the next move.
- First launch opens straight into a game against the gentle computer with a three-step coach that advances on the real actions (tap a corner well, tap it again, add a second orb to burst it).
- **Home sheet:** continue; new game against the computer (gentle, steady, sharp); two to four at the table; board small or large; puzzles (groups of ten with progress); today's puzzle; record; settings.
- **"?" sheet:** the rules in three short illustrated steps, a key of every mark, "Why?" for the last hint.
- **Take back:** against the computer it undoes your move and the reply, as often as you like; at the table one move; in puzzles it restarts the turn.
- **Puzzles:** a wrong first move is answered by the reply that escapes, with "They get away. Try again." and one button to retry.
- **End of game:** winner with their mark, number of turns, biggest cascade, watch the last turn again, play again.
- Settings: sound, haptics, larger text, high contrast, reduce motion, colours, cascade speed, place with one tap, show threatened wells, language, share anonymous usage statistics (with the kit's Privacy policy button).
- Do not copy `main.gd`, menu, help, sheet or layout code from any sibling game. Only the vendored kits (`addons`, `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `assets/sfx`) and the language loader `scripts/i18n.gd` may be copied. Earlier games were judged "one template" under Apple 4.3(a) for exactly this.
- Every press is ignored for 0.25 s after a screen or sheet changes (a double tap must not make a move).
- `layout_direction` of the board stays left-to-right in Arabic and Hebrew.
- The Android Back key closes a sheet, then opens Home; it never loses a game and never quits in the middle of a cascade.

## Languages

English plus 35: ar bg ca cs da de el es es_MX fi fr fr_CA he hi hr hu id it ja ko ms nb nl pl pt pt_BR ro ru sk sv th tr uk zh_Hans zh_Hant. **No Vietnamese.** All player-visible strings go through `tr()` with keys in `i18n/strings.csv` (`keys,en,...`). Until translations exist the CSV has only `keys,en`. Keep strings few and short. Where a device has no font for a language the game shows English and keeps the saved choice.

## Return notes and review

- The build has no local-notification bridge, so no reminder is sent and no reminder switch is shown. Do not add one.
- Review request through `scripts/foundry/review_bridge.gd` at the end-of-game screen after three completed games or puzzles on three distinct local days; one attempt per version and per 120 days (the vendored `review_gate.gd` does this).

## Telemetry

The vendored client only. `first_open`, `session_start`, `session_end`, `active_day` come from the kit. Add a gameplay event only if the kit's allowlist already has it (for example a completed-game event); read `scripts/telemetry/telemetry.gd` and do not invent names or properties.
