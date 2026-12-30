# Mind the Piano — design brief

Store name **Mind the Piano: Slide Puzzle**; bundle and package `com.streamentry.mindthepiano`; version 1.0.0, build 1. Idea IR-030 (Klotski / wooden sliding blocks). **Demand not validated. Age fit not validated.**

Skills loaded: `gamedev:puzzle` (solver first, order by measured difficulty, undo from day one), `gamedev:game-feel` (tiers, ease, effects end at rest).

## Brief
- **Player and job.** An adult of 40 or older who likes a sliding-block puzzle such as Klotski, wants one more room before bed, offline, with no advertisement after each one, and wants to be helped when lost without being handed the answer.
- **Search phrase.** "klotski" (US, en-US); second "sliding block puzzle". Search volume: unknown. "klotski offline" exists as a phrase, but returns general apps from the second result on.
- **Desk screen, Apple US, 2026-12-31** (Apple's search API and public review feed; nothing installed or played):

| Query | First results (ratings) |
|---|---|
| klotski | Math Klotski (0), Klotski by A. Berson (13 at 4.08), Unblock Me (42,328 at 4.84), Klotski puzzle game (59 at 4.64), Number Klotski (1) |
| klotski sliding block | Klotski Sliding Block Game (0), Klotski Sliding Puzzle (21 at 4.62, last updated 2020), Unblock Me, Klotski puzzle game, Unblock Me Premium (2,569 at 4.9) |
| sliding block puzzle | Numpuz (105,880), Sliding Block: Number Puzzle (6), Unblock Me, Jewel Sliding (14,689), Block Out (452,398) |

- **Complaints: thin evidence.** The feed gave 26 reviews for seven direct rivals, two of them with 1 to 3 stars, both about the same app and the same thing: "It's no fun to play a game, especially one that simple, if after every level there's an ad". Unblock Me's reviews were not read. No repeated complaint is established.
- **Our intended advantage (hypothesis, untested).** (1) Furniture, not planks: every piece is recognisable by shape and drawing. (2) A hint that knows the exact number of moves to the door from wherever you are, and first says only that. (3) Each cleared room is a bar of real music. (4) No ads. (5) Tap or drag.
- **Where we trail:** number of levels, ratings, a level editor, daily content, any player evidence. Many new Klotski apps came out in autumn 2026.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Closest of ours: Sliding Tiles (put numbers in order, one empty square). Different goal, pieces and thinking. Risk, stated plainly: Apple rejected some of our games under 4.3(a) on 2026-12-16, and this field is full of look-alikes.

## Design thesis
An architect's plan of a crowded flat, seen from above. Somewhere among the sofas stands a black grand piano, and it has to leave by the door. **Get it out and it plays:** the piano rolls out, and the next phrase of a well-known piece, arranged for piano, is printed on the stave and heard. Ten rooms are one piece of music. The list of rooms is the sheet music, and it fills with notes.

**Unconventional choice:** progress is a score you can listen to. No stars, no coins.

**Recognisable with name and colour hidden:** a grand piano seen from above among furniture, a double door, a line of music under the title.

## Rules as built (`scripts/rules.gd`)
A room is W by H squares (4 to 5 wide, 4 to 6 high), walls around it, perhaps a pillar or two that never move. A piece covers whole squares, never turns, never leaves the room. The door is two squares wide, in any of the four walls. **A move** slides one piece any distance along free floor, round corners too, without lifting it. The room is cleared when the piano (2 by 2) stands at the door. No piece can get stuck for good: every move can be taken back, so every position can still be solved.

Kinds: 0 piano 2x2; 1 single; 2 wide 2x1; 3 tall 1x2; 4 long 3x1; 5 long 1x3; 6 to 9 corner sofas of three squares, missing the top right, bottom right, bottom left, top left square of a 2x2.
Anchor: `y * W + x` of the top left corner of the piece's bounding box. Side of the door: 0 bottom, 1 right, 2 left, 3 top. `goal` = the piano's anchor at the door.

### Code contract: rules.gd (static, pure, `extends RefCounted`)
```
const CELLS := [...]                                  # per kind: Array[Vector2i] from the anchor
room(i) -> Dictionary    # {"i","ch","w","h","pillars":Array[int] cells,"side","goal","min","kinds":PackedInt32Array,"start":PackedInt32Array}
count() -> int ; chapter_of(i) -> int                 # 60 ; i / 10
cells_of(room, kind, at) -> Array[int]                # [] when it would leave the room
piece_at(room, pos, cell) -> int                      # piece index, -1 empty floor, -2 pillar
reach(room, pos, piece) -> PackedInt32Array           # anchors one move away, nearest first
path(room, pos, piece, to) -> PackedInt32Array        # anchors from the present one to `to`, one square at a time; empty if not reachable
slide(room, pos, piece, to) -> PackedInt32Array       # new positions; the SAME object when not legal; never mutates
solved(room, pos) -> bool
replay(room, moves) -> PackedInt32Array               # moves [[piece,to],...], JSON floats accepted; empty if anything is not legal or a move follows the end
key(room, pos) -> int                                 # 32 bit, see below
```
### Hint table: `data/rooms.bin` (`scripts/guide.gd`)
For every position that can be reached in every room, the exact least number of moves to the door. `key`: FNV-1a over the W*H squares, each byte = kind + 1 on a piece's anchor square, else 0 (a corner sofa missing its top left square still counts at its anchor; if two pieces share an anchor square the bytes add with the second times 16). `tools/rooms.c` refuses a room in which two positions share a key.
```
left(room, pos) -> int                    # least moves to the door; -1 if unknown (never for a reachable position)
next(room, pos) -> Dictionary             # {"piece","to","left"}: a move after which `left` is one less; {} when solved
```

## The sixty rooms
Six chapters of ten, any order, nothing locked. Least moves rise inside a chapter; the first room of each chapter is a rest after the last. Generated by `tools/rooms.c`, chosen by `tools/make_rooms.py`, proved again by `tools/verify_rooms.py` (separate code) and in the game's tests. No two alike, turned or mirrored. The well-known historical Klotski position is **not** in the game, and the text does not say it is.

| # | Piece of music | New idea |
|---|---|---|
| 0 | Ode to Joy (Beethoven, 1824) | small rooms, 4x4 |
| 1 | Minuet in G (Petzold, about 1725) | 4x5 |
| 2 | Cradle Song (Brahms, 1868) | pillars |
| 3 | Für Elise (Beethoven, 1810) | corner sofas |
| 4 | Gymnopédie No. 1 (Satie, 1888) | long tables and sideboards |
| 5 | Turkish March (Mozart, about 1783) | everything, 38 moves and more |

All six compositions are in the public domain. The arrangements (shortened to ten phrases), the piano sound and the recordings are ours, made by `tools/make_music.py` from `tools/score_source.py`. No recording or printed edition was used.

## First 30 seconds
First launch opens room 1. "Get the piano to the door. The marked piece goes first." The next move is marked with an arrow until the room is cleared once. Three moves and the door opens, the piano leaves, the first phrase of the Ode is printed and heard. Next.

## Touch
- **Tap a piece.** One place to go: it goes there. Several: the places are marked; tap one, or tap free floor the piece can cover. None: it shakes and says "Sofa: no room to move."
- **Drag a piece.** It follows the finger along free floor, corners included, and settles on the nearest square. A drag is one move.
- Undo takes back one move, without limit, also after the end. Restart is in the menu; Undo at the start takes it back. **A room left unfinished keeps its moves**, whichever way it is left.
- **Hint, first press:** "Fewest moves from here: 14." **Second press** on the same position marks the piece and the place. It never moves anything for you; a tap on the marked piece follows the arrow.

## Layout (nothing scrolls at 375x600, 375x667, 414x896)
Header (music title and room number, "?", Menu). The stave strip: this room's phrase, empty until the piano is out; ten small marks below it show which phrases of the piece are printed. The room. Sentence, two lines reserved. Undo, Hint, Next.
`unit` = one square, at least 46 px on a 375 px screen. Walls 0.28 unit; the door leaves lie shut in the opening and swing out, each drawing its arc, when the piano leaves. Red felt with three chevrons marks where the piano has to stand.

## Visual system
- **Type.** Playfair Display 700 for name, headings and numbers, as on a concert bill; Jost 500/700 for the rest, as on a plan. SIL OFL. No other game here uses either. Noto Music draws the clef and the sharps. 16 px floor, 18 px running text.

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #DDE7E3 | #10191C | page: celadon plaster |
| panel | #C8D8D2 | #1C2A2E | sheets, buttons |
| ink | #16262B | #EEF4F0 | text |
| soft | #3F565C | #B4C6C4 | second text |
| leaf | #8E2F23 | #F0A58F | primary button (piano felt) |
| on_leaf | #FFF6EE | #2A0E08 | text on it |
| guide | #9DB3AD | #3B5055 | hairlines |
| wall | #22383E | #060B0D | walls and pillars |
| floor, floor_dark | #E3C79A, #D9BA89 | #B89768, #AC8B5D | oak parquet |
| floor_line | #C6A673 | #957548 | its joints |
| wall_edge | #3A555C | #33474D | hatching, door leaves |
| stave | #8B8578 | #857E6E | the five lines |
| mark | #0B4F6C | #06283A | places to go, hint |
| paper | #FBF8F0 | #E9E2D2 | sheet music |
| note | #1B1B1F | #1B1B1F | notes on it |
| shade | black 58% | black 70% | behind sheets |

Furniture keeps its colours in both looks (`scripts/furniture.gd`): black piano with a gold frame, ivory keys and a red felt line; mustard armchair, plant, blue stool, lamp; moss sofa, gramophone with records, table with plates; blue bed, bookcase with coloured spines; corner sofas in brick and blue.
- Every kind is told apart by its drawing, never by colour alone. Soft shadow to the lower right; a lifted piece rises (larger shadow).
- Places to go: a dot where the middle of the piece would be. Picked: a solid frame. Hint: a dashed frame and an arrow along the way.

## Motion and sound
Slide 0.09 s a square, ease out, a soft stop. **Signature (1.6 s, a tap skips it):** the door swings open, the piano rolls out through it, the bar is printed note by note on the strip while it plays. The list of rooms plays a piece as far as it is printed. Reduce motion: everything at once, music still plays. Sound off: the notes are still printed. State never waits for animation.

## Copy voice
A foreman of a removals firm with thirty years on the stairs: dry, patient, exact. "Sofa first. It usually is." "Out in 12. Nobody could do it in fewer." Never "wrong", no exclamation marks.

## Text on the play screen
Title, one sentence of at most 14 words, three button words. The rest is behind "?".

## Help sheet
Three drawn steps: the piano goes to the door; pieces slide, never turn or lift; round a corner is still one move. A key of every mark. "Why?" for the last hint. Close gives focus back.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. The lines have not been read by a person.

## Icon direction
A black grand piano from above, squeezed at a slight angle into a doorway of a teal plan; ivory keys; warm oak floor behind it. No text.

## Screenshot story
1 get the piano out (a full room, a piece lifted) 2 every cleared room is a bar of music 3 a hint that counts 4 corner sofas and pillars 5 the sheet music list 6 the hardest room 7 dusk, larger text 8 another language.

## Data
No account, ads, purchases or online play. Progress is saved on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Timers, stars, move limits, streaks, a level editor, daily rooms, the historical position, health claims, any copied layout, art or recording.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: room cleared (number, moves over the least), hint pressed (first or second), room left unfinished.
