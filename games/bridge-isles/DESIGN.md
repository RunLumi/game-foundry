# Bridge Isles: design (1.1.0)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Promise

Hashi on a sunlit sea seen from above, for adults who like one honest logic puzzle at a time: every island gets its number of bridges, all islands end up joined, and never a guess. For adults 40+ (band to test first: 50 to 64, unverified). No timer, no lives, no claims about memory or health.

**Three words:** sunlit, handmade, sociable. **Signature moment:** the last bridge is laid and people with striped parasols walk out over every bridge, from the first island to the last.

**The unusual choice:** the rule is the reward. "All islands must be joined" is the rule newcomers forget; here one sees it come true, because everybody can walk everywhere.

## 2. Colors

Teal and gold come from the icon, which stays. Tokens in `scripts/palette.gd`, checked in `tests/test_colours.gd`.

| Token | Hex | Use |
| --- | --- | --- |
| `PAGE`, `PAGE_ALT` | `#0A4C54`, `#12626A` | the sea behind everything, keys |
| `SHOAL`, `SHALLOW`, `FOAM` | `#177E84`, `#2FA39F`, `#BFEDE2` | water round an island (decoration) |
| `SAND`, `INK` | `#F4C76F`, `#06272C` | an open island and its number |
| `GRASS`, `CREAM` | `#1B5C3D`, `#FFF4DC` | a finished island and its number |
| `WOOD`, `WOOD_DARK` | `#EFCB8E`, `#3B2110` | bridges and their rails |
| `ROOF` | `#D9573B` | roofs, buoys |
| `MUTED`, `GOLD`, `WARN` | `#C4E3DE`, `#F4C76F`, `#FFB9A8` | second text, main key, too many bridges |

**Never color alone:** a finished island is dark instead of light, ringed with trees, and has a house with a pennant; one with too many bridges has a dashed ring and a sentence; a buoy carries a cross or a bar.

## 3. Type

Young Serif (titles) with Commissioner (everything else), both SIL OFL. No other game of ours uses this pair. Smallest text 16 px (numbers on the largest boards; everything else 17). Chinese comes from cut Noto Sans SC and TC; other scripts from the device.

## 4. The page

One screen from 375x667, sea from edge to edge: name, "?" and menu; "Hard · Board 58"; ten islets for the ten boards around this one; the board; "Islands: 4 of 18"; one line that speaks only when there is something to say; undo, start again, hint. After a solve the hint key gives way to **Next**.

- The board takes the height first. In the four new books islands never stand side by side, so a finger has two squares for each: on 9x11 at 375x667 the squares are about 33 pt and the islands 66 pt apart.
- On the old 5x5 boards islands may touch. They are drawn smaller there, so that the bridge between them shows.
- The line under the board never takes more than two rows, so the board never moves. A long hint shows its first sentence; "?" has it all.
- Sheets come up from below, close with one tap, Escape or Back, and return the focus. Right-to-left languages mirror the page, not the board.

## 5. Playing

**A bridge**, three ways with one result: draw a finger from an island toward its neighbor (the finger may stop anywhere on the way), tap the water between them, or tap one island and then the other. Again gives a second bridge, once more none. Where an island wants only one bridge, the second step is left out.

**A buoy** is the player's note "no bridge here": hold a finger on the water. A bridge with a buoy means "no second one"; two bridges need no note, so holding there does nothing. At a keyboard: B, with an island chosen and its neighbor in focus.

**Dots** show where a bridge can still go; they vanish when an island is finished or a bridge lies across. A switch hides them.

A bridge across another is refused, the one in the way is shown, and the line says so. Where two open ways cross, a tap on the crossing means neither. Too many bridges are allowed, shown and said, because one often moves them. Undo takes back every change, "start again" included. A finished board changes by Undo and "start again" only.

**Board 1 teaches while the hands play:** a pointer draws the first bridge; each of the next brings one rule.

**Hints** (`scripts/logic.gd`, `scripts/hints.gd`): the first press shows the water it means, rings the islands the reason is about and says why; the second makes the step. A wrong bridge or buoy is named first. Five reasons, easiest first:

| Reason | What the line says | Step |
| --- | --- | --- |
| all | This island needs every bridge it can still get. | bridges |
| some | Its other neighbors cannot take enough bridges, so one goes here. ("Build where the hint points" when it means several places.) | bridges |
| close | A bridge here would cut these islands off from the rest. | a buoy |
| exit | This is the only way from these islands to the rest. | a bridge |
| leave | Without a bridge here, these islands would be cut off from the rest. | a bridge |

**Books**, all open: Small (the 180 boards of 1.0, 5x5, 5 to 8 islands), Easy (7x7, 9 to 13 islands, counting only), Medium (7x9, 13 to 18), Hard (8x10, 18 to 24), Expert (9x11, 25 to 31, at least two steps beyond counting). Inside a book the effort rises from board to board: it is the weighted number of steps, not a measured difficulty.

**Today's board** (`scripts/boards.gd`, `day_index`): 371 boards of their own: easy on Monday and Tuesday, medium, hard, expert on Sunday; one comes back after 53 weeks. The streak forgives one missed day.

**Screen reader:** every island says its place, its number, its bridges, and what lies in each direction.

**Review request:** after a solved, saved board, two quiet seconds, no sheet open; limits in `scripts/foundry/review_gate.gd`.

## 6. Motion

| What | Time | Reduce motion |
| --- | --- | --- |
| a bridge is laid plank by plank; the second splits off the first | 220 ms | at once |
| an island turns green, the house rises | 300 ms | at once |
| pointer of board 1 draws its bridge | 900 ms, again after a pause, until the first bridge | still |
| parasols set out from island to island | 900 ms each, about 3.6 s in all | they stand on the bridges at once |
| board slides in from the side | 280 ms | none |

Nothing flashes, and at rest nothing moves. The game never waits for an animation.

## Sound and haptics

- **Voice:** plucked family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only, soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.

| Event | Sound | Vibration |
|---|---|---|
| choose an island, buoy, bridges removed by Undo | soft tick | 8 ms, light |
| a bridge | light pluck | 14 ms |
| a bridge that finishes an island | gentle rising tone | two short pulses |
| one bridge too many, a bridge in the way | soft low cue, never a buzzer | two 22 ms pulses |
| solved | confirmation with a pluck | three pulses, the last strongest |
| next / previous board | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches in the menu, saved on the device. Both default on. The game is fully playable muted.

## Level plan

The first book keeps its boards and their order (`scripts/level_factory.gd`, `tools/levelgen/bridge-isles.py`, idea schedule in `scripts/level_plan.gd`): board 1 is the simplest, each board brings at most one new idea, a new idea comes at least every 12 boards.

The other books and the boards of the days (`scripts/level_books.gd`) come from `tools/levelgen/bridge_isles_books.py`. A board is kept when the five reasons finish it, when a separate search that knows none of them finds exactly one solution, and when no turned or mirrored copy is there already.

## Core loop

Look for an island whose number leaves no choice, draw its bridges, watch it turn green, see which neighbor is now decided. Then the parasols, then the next board, or tomorrow's.

## Events (names only)

`first_open`, `session_start`, `session_end`, `active_day` from the shared kit. Boards, moves and hints are not recorded.

## Not doing

Coins, lives, timers, rankings, loss of a streak, islands with question marks, boards of more than nine columns on a phone, a board editor, somebody else's boards.

## Not verified

Demand, age fit, real phones, sound by ear, haptics, VoiceOver and TalkBack, native review of 74 languages.
