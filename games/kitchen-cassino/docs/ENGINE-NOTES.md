# Engine notes

For the rules engine, the shuffle, the seat view, the computer player, the hint and the tally (`scripts/{rules,deal,seat_view,ai,hint,tally}.gd`). The exact signatures and data shapes are in the `## API` block at the top of `scripts/rules.gd`; the rules are in [CONTRACT.md](CONTRACT.md).

Run each test with `godot --headless --path games/kitchen-cassino --script res://tests/<name>.gd` after one import. `tests/independent.txt` lists the four. A `SCRIPT ERROR` or `Parse Error` in the output is a failure whatever the exit code says.

## Choices where the contract left one open

### Rules

- **Option keys:** `sweeps` (default true) and `to_11` (default false). Other keys are carried along untouched.
- **A build cannot be raised to a value that is already on the table**, whoever owns either build, with or without loose cards gathered in: `build_exists`, and no list offers it. Adding to the build of that value is unchanged. (An earlier version joined the two builds; an independent review had this changed, because one build changed hands without being picked.) With two builds picked, `why_not` answers `build_exists` when one would be raised to the other's value.
- **A multiple build cannot be raised** (`sum`). A build of 1 exists only as a multiple build (ace on ace).
- **A new build with no table card** is `nothing_taken`. A selected card that is not loose on the table is `sum`. Any wrong selection with a face card is `face_one_only`. A malformed action, which only a damaged save can hold, is `bad_action` (one code more than the contract lists).
- **Sweeps switch off:** the `sweep` event is still sent and `state.sweeps` still counts; no points and no receipt line. The tally counts sweeps made either way.
- **Nobody took a card all hand** (possible in theory): the table cards stay where they are and count for nobody.
- **Game:** the higher total wins once either side has reached the target; equal totals play another hand. The game record holds no dealer: the caller passes the deal to the other side each hand.
- **Events:** `captured` carries the played card in `card` and only the table cards (loose and build cards) in `cards`. `built` names the build in `id`.
- **`replay`** of a log with an illegal action returns an empty state with the error code, so that a caller cannot go on with half a hand.
- **Extra helpers** the screens can use: `why_not`, `Rules.default_options`, `Rules.target`, `Deal.new_seed`, `Deal.plan` (which card of the pack went where).
- **Very large tables.** The lists of moves walk every subset up to 14 loose number cards (captures) and 11 (builds). Beyond that, which only a line of play that hardly ever captures reaches, they hold large moves found greedily. `check`, `apply` and `action_for_selection` stay exact at any size. Without this one all-trail hand took more than ten seconds a move.
- Both lists are capped at 64 per card, the largest first.

### The sealed pack

- The random words are SHA-256 of the ASCII `<seed>:<counter>`, read as big-endian 32-bit words, with rejection sampling. `tests/test_deal.gd` pins two orders worked out by a second implementation in Python.
- `Deal.new_seed` takes 8 bytes from `Crypto.generate_random_bytes` and drops the sign bit, so a seed is a whole number from 0 to 2^63 - 1. Save it with `var_to_str` or as text: a JSON number rounds it.
- Deal order: 2, 2 (table), 2 twice over for the first deal; 2, 2, 2, 2 afterwards, the non-dealer first.

### Seat view, hint, tally

- The view also holds `seat`, `last_capturer` and `over`. It holds no seed, pack, other hand or log.
- The hint is the level 1 player's move, with the reason read off the move afterwards. Two reasons were added to the contract's examples so that a reason is never stretched: `take` (cards are taken and nothing more particular is true) and `lay_down`. `most_cards` means no other take puts more cards in your pile. `safe_trail` means the card scores nothing itself, no unseen card could then take the whole table (checked even with sweeps switched off), and none could take in one move a scoring card it could not take before. What the other side could build with the card is not looked at, so a screen should not say more than that. The full list is `Hint.REASONS`, with its meaning at the top of `scripts/hint.gd`. With no move to make the action is empty and the reason is "".
- The tally counts finished hands only (an unfinished one changes nothing). "Dealt" means put into a hand; a card laid on the table went to nobody. Record: `{hands, big: [a, b], little: [a, b], aces: [a, b], sweeps: [a, b]}`.

## The computer player

- **Level 0 (easy)** usually makes the richest take in front of it, one time in four whichever comes to hand; with nothing to take it lays down its least valuable card, or any card. It does not look at what it leaves behind.
- **Level 1 (steady)** scores every legal move: what it takes now, minus what the other side can be expected to take from the table it leaves (odds from the unseen cards), plus something for a build of its own that is likely to come back.
- **Level 2 (sharp)** takes the ten moves level 1 likes best, deals the unseen cards to the other side many times (always giving it a card for each build it owns), plays each deal to its end with a quick player, and keeps the move with the best average. In the last deal the other hand is known by elimination, and it searches the order of play.
- `AI.choose` returns `{}` when the hand is over or it is not the view seat's turn. It keeps nothing between calls, so it can run on a thread.
- No level remembers how the other side played; each move is worked from the view alone.

### What was tried

Level 2 against level 1 over the same 150 deals played twice with the chairs swapped (points per hand, level 2 ahead):

| Playouts per move | All orders tried from | Margin per hand (standard error) | Relative time |
| ---: | ---: | ---: | ---: |
| 420 | 2 cards | +1.08 (0.23) | 1 |
| 240 | 2 cards | +1.19 (0.21) | 0.65 |
| 240 | 1 card | +1.15 (0.24) | 0.25 |
| 160 | 1 card | +1.04 (0.25) | 0.2 |

The third line is what ships.

### Strength

Whole games to 21 with fixed seeds, every seed played twice with the chairs swapped. These larger runs, the table above and the timings below were measured before a raise into a taken value was refused; after that change `tests/test_ai.gd` gave the same win counts as before (367 of 400, 16 of 16, 41 of 64).

| Pairing | Games | Stronger level won | Hands | Mean margin per game, points |
| --- | ---: | ---: | ---: | ---: |
| Level 1 against level 0 | 2,000 | 93.2% | 6,258 | +12.9 |
| Level 2 against level 0 | 100 | 98.0% | 300 | +15.7 |
| Level 2 against level 1 | 400 | 62.5% | 1,396 | +3.6 |

`tests/test_ai.gd` runs a shorter version of the same three pairings (400, 16 and 64 games) and fails under 65%, 70% and 55% for the stronger level. These are computer players against each other; how hard each level feels to a person is not known.

### Speed

Desktop: Intel Core i5-13420H, Godot 4.7.2 headless, one thread, 1,152 level 2 moves over 24 whole hands:

| | mean | median | 99th percentile | longest |
| --- | ---: | ---: | ---: | ---: |
| Level 2, all moves | 13 ms | 14 ms | 45 ms | 98 ms |
| Level 2, first card of a deal | 27 ms | | | 98 ms |
| Level 1 | under 1 ms | | | |

With other heavy work running on the same machine, a run of `tests/test_ai.gd` saw a single move take 291 ms. A repeat after the rule change, while the machine was running erratically (a plain loop touching no game code varied from 250 to 923 ms), gave a mean of 85 ms and a longest move of 1.8 s. The cause of that slowness was not established, and the figures above should be taken again on a quiet machine.

Not measured on a phone or tablet.

## Not checked

- No run on a phone, tablet or exported build.
- The rules were not compared with another implementation or played by a person who knows Cassino; the referee in `test_rules.gd` was written from the same contract by the same agent, separately from the engine.
