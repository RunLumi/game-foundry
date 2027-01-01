# Sliding Tiles: design, version 1.1.0

> **Telemetry:** Configured native releases send minimal first-party usage statistics (app opens, sessions, active days). On by default, with a switch in the menu; builds without configuration send nothing. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Promise
A thing one would like to own: a walnut tray with tiles cut from one piece of wood. Out of order it is a jumble; in order it is whole again. Three words: **crafted, warm, unhurried**.

**Signature:** the grain joins up. Two neighbors that are both home close the groove between them. At the end the missing piece drops in, the grooves are gone, and light runs over the wood once.

**The unusual choice:** the number on a tile is the smaller thing. A tile is first of all a piece of a picture, and the eye learns to read the wood.

## 2. Rules
- n × n places, one of them empty. A push moves the tile pressed and all tiles between it and the gap by one place.
- The board is done when the tiles are in the order of the plan, with the gap bottom right.
- Orders: rows, columns, backwards, snake (every other row runs back), snail (from the middle outwards).
- Every start is checked by parity. 3×3 boards are those of 1.0 with their proven shortest way (6 to 26 slides).
- Count: a slide is one tile moving by one place; a push of three tiles counts three. Undo takes them back from the count.

| Book | Places | Boards | Ramp |
| --- | --- | --- | --- |
| Eight | 3×3 | 180 | 6 to 26 slides |
| Fifteen | 4×4 | 160 | 40 boards mixed by 10 to 166 random slides, then fully shuffled |
| Other orders | 4×4 | 80 | 32 boards lightly mixed, then fully shuffled |
| Twenty-four | 5×5 | 80 | 20 lightly mixed, then fully shuffled |
| Thirty-five | 6×6 | 40 | 10 lightly mixed, then fully shuffled |

Today's board: 3×3 on Monday, 5×5 on Thursday and Saturday, another order on Friday, otherwise 4×4.

## 3. Hints
A person's method, not the shortest way: the top row, the left column, the next row, until 3×3 is left; the last two tiles of each line go in together. The first press shows the tile (white ring), its place (brass corners), the push (arrow) and how many pushes are left; each further press makes one push. "Why?" in the help gives the reason. The 3×3 end, and every 3×3 board, is solved the shortest way; there each push rings its own tile and the place of that tile. Every press of the key counts as a hint and is told at the end; a board with hints sets no "Your best".

## 4. Color
Ratios: `tests/test_colours.gd`.

| Token | Hex | Use |
| --- | --- | --- |
| `WALL`, `WALL_LOW` | `#EBC9B8`, `#DFB5A1` | old pink plaster |
| `BENCH`, `KEY` | `#0F4650`, `#1B5863` | workbench and tools |
| `WALNUT`, `WELL` | `#5A3524`, `#22110B` | tray, its floor |
| `INK`, `MUTED` | `#2B1310`, `#5E342B` | text |
| `BRASS` | `#F2C14E` | pin, corners, Next |
| `TILE_INK` | `#33160B` | numbers cut into wood |

No other game here stands on pink; petrol blue makes the orange of the wood glow.

## 5. Type
Bitter 800 (title, numbers: a slab that looks cut with a chisel) and Fira Sans SemiBold/ExtraBold (everything else). Both SIL OFL. The pair is used by no other game here. Text 16 px or more.

## 6. Page
From the top: plan of the finished board (always there; tap for a large one), name and board, "?", menu. The tray in the middle. Below it one line of counts and two lines of words. At the bottom, in reach of the thumb, a workbench with Undo, Face, Hint, Boards; on a finished board Next takes the place of the last two. Nothing moves when text changes. At most 640 wide on a tablet.

Home is shown by shape: closed groove and brass pin. High contrast draws number tiles plain with black numbers.

## 7. Motion and sound
| Event | Motion | Sound, vibration |
| --- | --- | --- |
| push | tiles follow the finger; 130 ms to rest | wood click; a softer bell when a tile comes home |
| pulled less than a third | slide back 130 ms | none |
| not in line | the tile leans, 180 ms | none |
| done | last piece drops 420 ms, light 900 ms | chord |

Reduce motion: everything stands at once.

## 8. Voice
Short, plain, a little dry, like a joiner who shows you something. Facts, never praise or pressure. "In order."

## 9. Nudges
Idea: the tray speaks about the one tile that is still out ("The 12 and the 15 have changed places again. Nobody admits it."). Trigger: a board left with at most three tiles away from home. **Not in this version:** the shared kit has no bridge to the phone's notifications yet, so nothing is asked or sent.

## 10. Store pictures
Lead with the heron half done, then the fox whole, 15 numbers, hint, 6×6, orders, books, Larger text. Icon: see `store/assets/sliding-tiles/`.

## 11. Not doing
Timer, stars, coins, photos from the camera roll (would need a permission and a new privacy answer), endless random shuffles (540 boards and one a day for now), a shortest way for large boards (cannot be proven on a phone).

## 12. Events a player can cause
Push by tap, pull or key; refused tap; undo; face; hint shown; hint pushed; board done; next; board opened; today's board; start again; language; settings; backup copied or restored.
