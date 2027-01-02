# Kitchen Table Cassino: build contract (launch-factory run 20270102-103126)

The agreement between the agents that build this game. The rules engine, the computer player and the screens are written from this text, not from a sibling game's code.

## Product

- Store name **Cassino Offline: Kitchen Table**. Name in the app **Kitchen Table Cassino**. Slug `kitchen-cassino`. Bundle and package `com.streamentry.kitchencassino`. Version 1.0.0, build 1. Godot 4.7.2, GDScript, portrait phone first, tablet supported.
- Queue rank 95, idea IR-172 (Cassino, "cassino card game offline"). **Demand not validated. Age fit not validated.**
- Free, no ads, no purchases, no coins, no account, no online play. Plays fully offline. Only the factory telemetry.
- One person against one computer player. No pass-and-play, no three or four players in 1.0.0.

## Brief (Apple's public search, listing and review feeds, US, read 2027-01-02)

- **User:** an adult 40+ in the United States who learned Cassino at a family table and wants to play it again, alone, on a phone. Age fit: unknown.
- **Job:** play a game to 21 against a computer that keeps to the same rules, and see why every move was legal and every point was scored.
- **Search phrase:** "cassino card game". Demand looks small (the leader has 311 US ratings).
- **Rivals:**
  - Cassino!, Michael Dokken, 311 ratings, 3.74, updated 2026-11-21, https://apps.apple.com/us/app/id527702079. 1 to 3 computer players at four levels, local and online multiplayer, Game Center, tutorial, English only.
  - Cassino: Classic Card Game, Soelleth LLC, 15 ratings, 4.67, updated 2026-12-27, https://apps.apple.com/us/app/id6831444842. Free on Easy; two harder levels, other targets, the sweeps switch and statistics behind a one-time purchase; tutorial; English only.
  - Casino Card Game, Paris Pinkney, 10 ratings, 3.7, https://apps.apple.com/us/app/id697850553.
  - Pocket Cassino, Pocket of Games, 5 ratings, 3.2, https://apps.apple.com/us/app/id6475610484.
  - La Scopa, OutOfTheBit, 3,407 ratings, 4.72 (the Italian cousin, other rules), https://apps.apple.com/us/app/id376825329.
  - Cassino Card Game, Michael Holloway, no ratings, updated 2026-12-20, https://apps.apple.com/us/app/id6831315341. Found by the review, not by the first search. Its listing states takes, builds and trails against the computer, head to head or with a partner.
  - Cassino Royale, PikeSquare, 1 rating, updated 2026-10-25, https://apps.apple.com/us/app/id6780693107. Its listing states a coach that explains the computer's moves, a tutorial and coins for card backs.
  - Cassinito, Inoa Labs, 4 ratings, updated 2026-12-22, https://apps.apple.com/us/app/id6822925423. Its listing states no ads, five languages, two to four players and teams, Game Center matches, rule variants and a daily puzzle.
- **Recurring complaint** (Cassino!, newest 130 US reviews on the feed, 92 with three stars or fewer): the computer "cheats" (it "always has the card", it makes builds "it doesn't have the cards for" although a switch forbids that), the deal is not believed, rules differ from the ones the player knows (face cards used in builds, a new card drawn after every play), ads cover the running count. Whether any of it is true of that app is unknown and we never say so.
- **Our measurable advantage (a hypothesis until checked against the rivals in play):**
  1. **Every move written out as a sum**, the computer's as well as yours ("8 takes 5 + 3"), and every illegal move refused by the one rules engine both players go through. A build is only possible if its owner holds the card that takes it: tested.
  2. **A computer that is given only what its seat has seen**: tested.
  3. **The receipt:** after each hand every point is listed with the cards that earned it.
  4. **The pack:** a fingerprint of the shuffled pack is shown before the first card; after the hand the whole pack can be opened in order.
  5. Every level and rule switch free; no ads, no purchases; 36 languages.
- **Not a lead (corrected 2027-01-02 after the independent review, which found three more rivals):** rivals' listings already state that moves are explained, that builds are held to the rules, that the computer sees only its own seat, and that there are no ads. By the listings read, only the card-by-card sum, the receipt that names each card and the opened pack are not claimed by another. Nothing was compared in play.
- **Where we will lose:** no multiplayer of any kind, one opponent only, no Game Center.
- **Stop condition:** if after 60 days on the store it has under 30 installs, or Apple or Google call it repetitive, it gets no further work.

## Rules (the Anglo-American Cassino of pagat.com, https://www.pagat.com/fishing/cassino.html, read 2027-01-02)

Where pagat is silent, the choice made here is marked **(our choice)** and must be written on the help sheet.

### Cards and deal

- 52 cards. Ace counts 1, 2 to 10 count their pips, J Q K have no number.
- Deal: 2 to the non-dealer, 2 face up to the table, 2 to the dealer, then the same again: 4 each and 4 on the table. When both hands are empty, 4 more each, none to the table. Six deals use the pack; the last one is announced ("Last deal").
- The non-dealer plays first. The deal passes to the other side each hand.

### A turn: play one card and do one of three things

1. **Capture.** A number card of value v takes any loose number cards of value v, any disjoint sets of loose number cards that each add to v, and any builds of value v. The player chooses how many of them to take; taking none is not a capture. Each table card is used once. A face card takes exactly one loose card of its own rank, nothing else.
2. **Build.** The played card stays on the table in a build. Face cards never take part. A build has a value 1 to 10, a list of cards and an owner.
   - *New build:* the hand card plus one or more loose cards, split into one or more groups that each add to the same value V. One group: a single build (V = the total, 2 to 10). Two or more groups: a multiple build of V.
   - *Raise a single build* (own or the other side's): the hand card is added and the value becomes old + card value, at most 10. Loose cards that add to the new value (in one or more groups) may be gathered in at the same time, which makes it multiple. Loose cards alone never change a build's value. A multiple build's value never changes.
   - *Add to a build of V:* the hand card, alone or with loose cards, adds to exactly V (further groups of loose cards that add to V may come too); the build becomes multiple.
   - The builder must still hold, after the move, a card of the build's value.
   - **(our choice)** Only one build of each value can be on the table: if a build of V is there, new groups of V are added to it, not built beside it, and a build cannot be raised to a value that is already on the table (`build_exists`).
   - **(our choice)** The owner of a build is whoever last made, raised or added to it.
3. **Trail.** Lay the card face up on the table. A card may be trailed even if it could capture. A player who owns a build may **not** trail.

**Keeping the card:** a player who owns a build of value V must, after any move that leaves that build on the table, still hold a card of value V. A move that breaks this is illegal.

**Sweep:** a capture that leaves the table empty (no loose card, no build). The last capture of the hand counts too if it empties the table by the capture itself.

### End of the hand and score

- When the pack and hands are used up, the cards left on the table go to whoever captured last. That is not a sweep.
- Points: most cards 3, most spades 1, 10 of diamonds 2, 2 of spades 1, each ace 1, each sweep 1. A tie for cards or spades scores nobody.
- A game is to 21 (switch: 11). If both reach it in the same hand the higher total wins; if equal, another hand.
- Switches, all free: **Sweeps count** (on), **Play to 11** (off), **Four-colour suits** (off).

## The sealed pack (every sentence here must be true of the code and tested)

- `Deal.shuffle(seed)` is a pure function from a 64-bit seed to an order of the 52 cards (Fisher-Yates driven by SHA-256 of the seed and a counter, with rejection sampling, so the order never depends on the Godot version). The seed comes from the operating system's random source (`Crypto.generate_random_bytes`) when a hand starts. Nothing else feeds it. A test reads the dealing path's source and fails if it mentions score, level or history.
- `Deal.fingerprint(seed, pack)` = first 8 hex characters of SHA-256 over the ASCII `<seed in decimal>:<c1>,<c2>,...,<c52>`. Shown on the table before the first card and on the opened pack with the seed.
- The computer player gets only a `SeatView`. A test fails if the AI can reach the pack or the other hand.
- A saved hand is `{seed, dealer, options, log}`; loading replays the log through the rules from the seed. A log with an illegal action is rejected.
- The tally counts, per side since install: hands, times dealt the 10 of diamonds, times dealt the 2 of spades, aces dealt, sweeps made. Plain counts only. It never says "fair" or "proved".

## Engine API (owned by the rules agent; pure, RefCounted, static functions, no scene, no autoload)

Files in `scripts/`: `deal.gd`, `rules.gd`, `seat_view.gd`, `ai.gd`, `hint.gd`, `tally.gd`. Card ints 0..51 = `suit * 13 + rank`, suits 0 clubs, 1 diamonds, 2 hearts, 3 spades, ranks 0 = ace .. 9 = ten, 10 J, 11 Q, 12 K.

- `Rules.suit(c)`, `Rules.rank(c)`, `Rules.value(c)` (1..10, 0 for faces), `Rules.is_face(c)`, constants `Rules.BIG_CASINO` (10 of diamonds), `Rules.LITTLE_CASINO` (2 of spades).
- `Rules.new_hand(seed: int, dealer: int, options: Dictionary) -> Dictionary`: plain data only (ints, arrays, strings, bools, dictionaries), safe for `var_to_str`. Keys at least: `seed, dealer, turn, deal_no` (1..6), `pack, hands` (2 arrays), `table` (loose card ids in the order laid), `builds` (array of `{id, value, cards, owner, multiple}`), `taken` (2 arrays), `sweeps` (2 ints), `last_capturer` (-1/0/1), `over, log, options`.
- Actions: `{"type":"trail","card":c}`, `{"type":"capture","card":c,"loose":[ids],"builds":[build ids]}`, `{"type":"build","card":c,"loose":[ids],"onto":build_id or -1,"value":v}`. `loose` and `builds` are sorted ascending.
- `Rules.check(state, action) -> String`: "" if legal, else a short error code (`not_your_card, face_one_only, sum, no_such_build, no_card_to_take_it, owner_cannot_trail, keep_your_card, build_exists, over_ten, faces_cannot_build, nothing_taken, game_over`).
- `Rules.apply(state, action) -> Dictionary`: `{"state": new_state, "events": [...]}`; an illegal action returns `{"state": the same state, "error": code, "events": []}`. It never changes the given dictionary. Events, in order, as `{"kind": ...}`: `played` (seat, card), `captured` (seat, cards, builds), `sweep` (seat), `built` (seat, build id, value, multiple), `trailed`, `dealt` (deal_no, last), `residue` (seat, cards), `over`.
- `Rules.captures_for(state, card) -> Array` of capture actions (all legal subsets, largest first, capped at 64), `Rules.builds_for(state, card) -> Array`, `Rules.legal_actions(state) -> Array`.
- `Rules.action_for_selection(state, card, loose_sel: Array, build_sel: Array) -> Array`: the legal actions that use exactly the selected table cards and builds (with nothing selected: the trail). The screens build their buttons from this.
- `Rules.explain(state, action) -> Dictionary`: `{"kind": "take"|"face"|"build"|"raise"|"add"|"trail", "value": v, "groups": [[card ids of each group adding to v]], "builds": [...]}` so a screen can write "8 takes 5 + 3".
- `Rules.score(state) -> Dictionary` (only meaningful when over): `{"lines": [{"key": "cards"|"spades"|"big"|"little"|"ace"|"sweep", "seat": 0/1/-1, "points": n, "cards": [ids], "count": [a, b]}...], "total": [a, b]}`. One `ace` line per ace captured.
- `Rules.match_new(options)`, `Rules.match_apply(match, score) -> match` with `points: [a, b]`, `hands`, `winner` (-1 until decided).
- `Rules.replay(seed, dealer, options, log) -> Dictionary` `{"state": ..., "error": ""}`.
- `SeatView.of(state, seat) -> Dictionary`: own hand, table, builds, both taken piles, sweeps, counts of the other hand and the pack left, dealer, turn, deal_no, options, and `unseen` (the cards this seat has never seen: pack remainder and other hand, sorted).
- `AI.choose(view, level, rng_seed) -> Dictionary` (an action), levels 0, 1, 2. The levels must differ measurably: a test plays many games per pairing with fixed seeds and the stronger level wins more than half with a stated margin. Level 2 may sample the unseen cards (determinisation) and play the deal out; it must choose in well under a second on a phone (state the measured desktop time in a comment and in the report). Deterministic for a given view and rng_seed.
- `Hint.for_view(view) -> {"action": ..., "reason": key, "cards": [...]}`. Reason keys must be facts that are true of the position (for example `sweep`, `big_casino`, `little_casino`, `aces`, `most_cards`, `spades`, `build_for_later`, `safe_trail`, `only_move`); a test checks each kind over many random positions. It never claims "best move".
- `Tally.new_record()`, `Tally.add_hand(record, state) -> record`.

Tests first, in `tests/test_rules.gd`, `tests/test_deal.gd`, `tests/test_ai.gd`, `tests/test_hint.gd` (each a `SceneTree` script, exit code 0 on success, printing `FAIL ...` lines on failure, like other games' tests). The rules tests play tens of thousands of random hands to the end checking invariants (52 cards accounted for at every step, every state has a legal action or is over, replay gives the same state, owners always hold their card, an independent referee written separately inside the test agrees on every capture's sums and the final score). Keep the whole engine test run under about 4 minutes on a desktop.

## Screens (owned by the screens agent; identity in DESIGN.md)

- `scenes/main.tscn` + `scripts/main.gd` and its own files. Do **not** copy `main.gd`, `pages.gd`, `sheets.gd`, `save.gd`, `table.gd`, menu, help or layout helpers from any sibling game: earlier games were judged "one template" for exactly that (Apple 4.3(a)). Only the vendored kits (`addons`, `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `assets/sfx`) and the language loader `i18n.gd` may be copied.
- No Vietnamese anywhere. 36 languages: English plus 35. All player-visible strings go through `I18n.t()` with the English text as the key, collected in `i18n/ui/en.json` (`{"English": "English"}`) by `tools/i18n_extract.py`; `tools/i18n_build.py` builds `i18n/strings.csv`. Translations are written later by another agent: until then only English is built. Strings with variables use `{name}` marks (`"{v} takes {sum}"`) or `%d`, never string concatenation of sentence parts.
- Telemetry events only from the kit's list (`level_start`, `level_complete`, `hint_used`, `tutorial_complete`, `feature_used`), with the allowed properties (`level`, `duration_seconds`, `result`, `source`, `feature`). The settings page has "Share anonymous usage statistics" (`Telemetry.switch_in`) and the privacy link.
- Review request: `foundry/review_gate.gd` + `review_bridge.gd`, a completed hand is the completion, never during play.
- Return notes: `scripts/nudges.gd` with at least 20 hand-written lines per kind, two kinds (`peg`: a build of yours is on the table; `open_hand`: a hand left in the middle), using `foundry/nudge_scheduler.gd`. The build has no notification bridge, so nothing is scheduled and no reminder switch is shown; say that at the top of the file. Lines carry no numbers, no score, no names of people, no guilt.
- Tests vendored or written: `test_contrast`, `test_text_size` (16 px floor), `test_safe_area`, `test_ui_sweep` (3,000 random taps at six sizes, Larger text on and off), `test_help_sheet`, `test_card_deck`, `test_save`, `test_scene`, `test_flow`, `test_fit` (no control past the screen edge at 375x667 and 414x896 with a crowded table), `test_locales`, `test_menu_links`, `test_nudge_rules`, `test_release_config`, `test_apple_net` if the preset ships the add-on.
- `tools/qa_shot.gd` at the repo root captures screens: it calls `app.qa_mode(name)` on the main scene (read `tools/qa_shot.gd` to see the exact contract) and saves a PNG. Provide these modes: `home`, `deal` (a fresh hand with the fingerprint), `play` (mid-hand with a capture selected), `build` (a build with a peg on the table), `sweep`, `receipt` (end of hand), `pack` (opened pack), `help`, `settings`, `large` (play with Larger text).
