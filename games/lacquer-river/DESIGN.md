# Lacquer River — design brief

Store name **Lacquer River: Chinese Chess**; bundle and package `com.streamentry.lacquerriver`; version 1.0.0, build 1. Idea IR-026 (Xiangqi). **Demand not validated. Age fit not validated.**

Skills followed through the reference game (not loaded again): `gamedev:puzzle`, `gamedev:game-ui-ux`.

## Brief
- **Player and job.** An adult of 40 or older who plays or once played chess, or grew up watching this game, does not read Chinese (or wants larger pieces), and wants to play whole games alone and offline without being crushed.
- **Search phrase.** "chinese chess offline" (US, en-US); second "xiangqi". Search volume: unknown.
- **Desk screen, Apple US, 2026-12-30** (Apple's search API and public review feed; nothing installed or played):

| Query | First results (ratings) |
|---|---|
| chinese chess offline | Chinese Chess Offline: Xiangqi (23 at 4.35), Chinese Chess - Best XiangQi (1,103 at 4.62), ™ Chinese Chess (174 at 4.37), Chess & Chinese Chess: Offline (0), Chinese Chess Lite (65 at 4.62) |
| xiangqi | Xiangqi Chinese Chess Online (477 at 4.67), Chinese Chess - China game (3,131 at 4.8), Best XiangQi, Xiangqi - Play and Learn (138 at 4.38) |
| learn xiangqi | seven of ten results have 0 ratings and were updated in November or December 2026 |

- **Complaints.** The feed returned reviews for only 3 of 9 rivals: 15 reviews, 3 of them with 1 to 3 stars. One matters here: "I want one with international pieces so I can share with my friends who don't read Chinese but they are not available here" (™ Chinese Chess, 2025-01-03: they had to be earned or bought). The other two are about levels and ranking. **This is thin evidence**; the other six rivals: unknown.
- **Our intended advantage (hypothesis, untested).** (1) Picture pieces from the first second, free. (2) The three rules that trip newcomers — the horse's leg, the elephant's eye, the cannon's screen — are drawn on the board at the piece that causes them. (3) Check and checkmate are explained on the board. (4) A beatable first opponent. (5) No ads.
- **Where we trail:** strength, online play, game records, opening study, ratings, any player evidence. The field is filling quickly with new apps.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand; fold into a board-game suite.
- **Standalone or suite.** No game of ours has these rules. Closest: Turncoat Shogi (drops and promotion, 5x5 or 9x9 squares) and Chess Puzzles Table (western chess, puzzles only). Risk, stated plainly: Apple rejected some of our games under 4.3(a) on 2026-12-16.

## Design thesis
A lacquered board with a real river through the middle. Your pieces are cinnabar lacquer with a scalloped, petal-shaped rim; theirs are black lacquer with a plain double rim and mother-of-pearl pictures. **Take a piece and it falls into the river**, and drifts to the bank among the others taken in this game. The river is the score.

**Unconventional choice: the board shows what is in the way.** Lift a horse and a small bar sits on the leg that blocks it, with the lost jumps ghosted. Lift a cannon and a low arc leaps over the piece it uses as its screen. No other rule needs memorising before the first move.

**Recognisable with name and colour hidden:** round petal-rimmed and double-rimmed discs on the crossings of lines, a wide band of water with small discs afloat in it, two crossed palaces.

## Rules as built (`scripts/rules.gd`)
9 files by 10 rows of **points** (pieces stand where lines cross). Row 0 is the top. Side 0 (you, cinnabar) sits at the bottom and moves up; side 1 (black) at the top. The river lies between rows 4 and 5. Palaces: files 3 to 5, rows 7 to 9 (side 0) and rows 0 to 2 (side 1).
- Side 0 moves first, except with a head start: then side 1, which plays without a horse, a rook or both, moves first.
- **General:** one step straight, inside the palace. **Advisor:** one step diagonal, inside the palace. **Elephant:** exactly two steps diagonal, not across the river, and not when the point in the middle (its eye) is occupied. **Horse:** one step straight, then one diagonal outward; not when the point one step straight (its leg) is occupied. **Rook:** any distance straight. **Cannon:** moves like the rook, but takes only by jumping over exactly one piece of either side (its screen). **Soldier:** one step forward; once across the river also one step sideways; never back.
- **Facing generals:** the two generals may never stand on the same open file with nothing between them. A move that leaves them so is not allowed.
- A move that leaves your own general open to capture is not allowed.
- **End.** The side to move with no legal move loses, in check or not. The same position with the same side to move for the third time ends the game: if exactly one side gave check with every one of its moves since the first of the three, that side loses; otherwise it is a draw. 120 moves in a row (60 by each side) without a capture is a draw. 400 moves is a draw. **Chasing a piece for ever is not judged** (tournament rules do); "?" says so.

### Code contract: rules.gd (static, pure, `extends RefCounted`)
Point `p = row*9 + col`. Piece `v`: 0 empty, else `type | side<<4`. Move `m = to | from<<7`.
```
const COLS := 9 ; const ROWS := 10 ; const POINTS := 90
const GENERAL := 1, ADVISOR := 2, ELEPHANT := 3, HORSE := 4, ROOK := 5, CANNON := 6, SOLDIER := 7
const MOVE_LIMIT := 400 ; const QUIET_LIMIT := 120 ; const REPEATS := 3
new_game(head:int=0) -> Dictionary     # head 0 none, 1 one horse, 2 one rook, 3 a rook and a horse: removed from side 1's left as seen by the player (row 0: horse col 1, rook col 0)
from_position(board:Array, turn:int) -> Dictionary
from_fen(text:String) -> Dictionary    # "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w": upper case = side 0, w = side 0 to move; b/e elephant, n/h horse, a advisor, k general, r, c, p
  # state: {"board":PackedInt32Array(90),"turn":int,"head":int,"log":Array[int],"keys":Dictionary,"quiet":int,
  #         "over":"" | "mate" | "stuck" | "repeat" | "perpetual" | "quiet" | "long","winner":-1|0|1}
move(from,to) -> int ; to_of(m) ; from_of(m)
side_of(v) -> int ; type_of(v) -> int
pseudo_moves(board, turn, captures_only:=false) -> PackedInt32Array    # fast; may leave the own general open
apply_fast(board, m) -> int            # mutates in place, returns the captured v ; undo_fast(board, m, captured)
attacked(board, p, by:int) -> bool     # by any piece of `by`, including the enemy general down an open file when p holds a general
general_point(board, side) -> int      # -1 if none
in_check(board, side) -> bool          # attacked, or facing generals
legal_moves(st) -> Array[int] ; targets(st, from) -> Array[int]
blocks(board, from) -> Array           # what is in the way of the piece on `from`, for drawing:
  # {"kind":"leg"|"eye","at":p,"to":[lost points on the board]} for a horse or elephant with that point occupied (lost points only those it could otherwise land on)
  # {"kind":"screen","at":p,"to":[t]} for a cannon that can take the enemy on t by jumping the piece on `at`
why_not(st, from, to) -> String        # "" legal | "over" | "own" | "leg" | "eye" | "river" (elephant would cross) | "palace" (general or advisor would leave)
                                       # | "screen" (cannon: landing on an enemy without exactly one piece between) | "between" (rook, or cannon moving to an empty point, with a piece in the way)
                                       # | "facing" (generals would face) | "open" (own general open to capture) | "reach"
play(st, m) -> Dictionary              # new state; the SAME object unchanged if not legal; never mutates st
replay(head, log:Variant) -> Dictionary  # {} if anything is not legal; accepts JSON floats
checkers(st) -> Array[int]             # points of pieces that attack the general of the side to move (the enemy general when facing)
mate_reasons(st) -> Array              # when the side to move has lost: for each palace point one straight step from its general: {"p":point,"kind":"covered"|"own","by":[points]}; "by" = attackers if the general stood there
taken(st) -> Array                     # [pieces of side 0 taken, pieces of side 1 taken]: PackedInt32Array(8) counts by type, start army (with the head start removed) minus what stands on the board
```
`keys` maps a position key (board and side to move) to `[times seen, log length when first seen]`.

## The computer (`scripts/ai.gd`, `scripts/ai_eval.gd`)
```
const LEVELS := ["gentle","fair","steady","sharp"] ; const SHARP_BUDGET := 6000 ; const STEADY_BUDGET := 400000
class Search: var cancel := false ; var nodes := 0
choose(st, level, rng, search, budget:=0) -> int     # a legal move, or -1 when none. budget 0 = the level's own
hint(st, search, budget:=0) -> {"m":int,"kind":"mate"|"take"|"safe"|"check"|"look"}
```
- **Pearl (gentle)** a beginner: likes to go forward and take things, overlooks threats to her own pieces, sees a mate in one some of the time.
- **Walter (fair)** knows the moves: one ply and an exchange check.
- **Nora (steady)** two plies plus an exchange check. Always takes a mate in one.
- **Viktor (sharp)** alpha-beta, iterative deepening, move ordering, quiescence on captures, a **fixed node budget** so the answer is the same on every phone; on a thread. Aim: at most 2 s a move on the build machine (Apple M4). A clock is only a safety net.
- One ladder, measured in seeded games (30 per match for the first two, 24 for the rest, two seed sets; undecided after 160 moves is judged by material) against "casual", a fixed test player who takes a mate in one, takes what is unprotected and saves what is attacked. Its score: 0.87 and 0.77 against Pearl, 0.53 and 0.37 against Walter, 0.12 and 0.08 against Nora, 0.00 and 0.02 against Viktor. Each level beats the one below: 0.92 and 0.92, 0.90 and 0.75, 0.92 and 1.00. Viktor played these with a quarter of his budget. Against people: not measured.
- Same game number and same log give the same answer. Hint kinds are facts checked on the board. We never call Viktor strong.

## Crossings: 60 small endings (`scripts/problems.gd`)
Full board, few pieces. You move first and **every one of your moves must give check**; the other side tries everything. Six chapters of ten, any order, nothing locked. **Exactly one first move works**, proven by `tools/crossings.c`, again by `tools/verify_problems.py` (separate code) and again in the game's tests. Both generals are on the board.

| # | Chapter | Promise |
|---|---|---|
| 0 | First crossings | Checkmate in one move, by a rook |
| 1 | Over the screen | Checkmate in one move: the cannon must be giving check in the final position |
| 2 | The horse's leg | Checkmate in one move by a horse |
| 3 | Face to face | Checkmate in one move that works only because your general looks down the open file (with your general removed it is no longer mate) |
| 4 | Two moves | Checkmate by your second move |
| 5 | Three moves | Checkmate by your third move |

A wrong check is answered on the board by the reply that defeats it, and one sentence says how. Undo takes both back. A move that is not a check is refused with the reason. Nothing is counted against you. Own seeded generator, none from a book, site or app; no two alike, mirrored ones included. No piece of yours that does nothing: removing any one (not the general) breaks the solution. Black's advisors and elephants stand on natural points and may only fill an escape point. Starts look like real endings: nothing of yours on the top row, defenders in every entry of chapters 1, 2, 4 and 5, solving pieces from the left, the middle and the right. At most 9 pieces on the board, at most 7 in chapter 0. The first crossing: your rook gives mate straight ahead, two taps.
```
const LIST := [{"chapter":int,"at":[p,v,p,v,...],"n":moves}, …]
count() ; chapter_of(i) ; start(i)->state ; replay(i, log)->state or {}
status(i, st) -> "play" | "solved" | "failed"
works(i, st, m) -> bool                     # m keeps the shortest forced mate within the moves left
answer(i, st) -> int                        # their reply: longest defence, or the one that gets away
hint(i, st) -> int                          # the move that works, or -1
why_failed(i, st_before_reply, reply) -> "step" | "take" | "block"
```

## First 30 seconds
First launch opens on First crossings 1. "Slide the rook to the top edge." The board has two rooks, so the right one and its target are marked until the crossing is solved. Two taps and it is checkmate, with the escape points explained. After three crossings the button "Play Pearl" appears. With a game in progress it says "Keep playing".

## Touch
Tap a piece: it lifts, its points get marks, the sentence says how it moves. Tap a point to go there. Tap another of your pieces to change. Tap it again to put it down. Dragging works too. A refused tap says why. Undo against the computer takes back your move and its reply, any time before the game is over. A tap picks the nearest point.

## Layout
Header (name or crossing number, "?", Menu). Board, full width. Sentence (two lines reserved). Actions: Undo, Hint, Next (New game in a game). Nothing scrolls at 375x600, 375x667 and 414x896.
Board geometry: `unit` is the distance between files. Rows are one unit apart; the river band (between rows 4 and 5) is **1.55 units** tall and holds the taken pieces at 0.56 unit across, stacked by type: theirs from the left bank, yours from the right. Width = 9 units plus the edge; height = 8 + 1.55 + 1 units plus the edge. Discs are 0.90 unit across.

## Visual system
- **Type.** Alegreya 700 for name, headings, numbers and letter faces; Commissioner 500/700 for the rest. SIL OFL. No other game here pairs them. 16 px floor, 18 px running text. Chinese faces: LXGW WenKai TC, cut to the 14 characters.
- **Faces** (Menu): *Pictures* (default, our own drawings: plumed helmet, fan, elephant's head, horse's head, wheel, cannon, spear and shield), *Letters* (G A E H R C S), *Chinese* (帥仕相傌俥炮兵 for cinnabar, 將士象馬車砲卒 for black).

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #F1E9DA | #1B1614 | page |
| panel | #E3D6BF | #2B2320 | sheets, buttons |
| ink | #2A1B14 | #F5ECDD | text |
| soft | #5F4A3C | #CDBCA8 | second text |
| leaf | #0E5558 | #7CC8C4 | primary button (deep water) |
| on_leaf | #F4FBF8 | #06201F | text on it |
| guide | #B7A48A | #57483F | hairlines |
| field | #E2BE7E | #C79F5E | board: gold lacquer |
| field_edge | #6B3A1E | #3A2114 | board edge |
| line | #5A2F18 | #3B1E0F | ruled lines |
| water | #0F4A50 | #0C3A40 | the river |
| foam | #BFE3DC | #A9D3CC | wave lines (drawn faint) |
| cinnabar | #B3261E | #A3231A | your discs |
| cinnabar_ink | #FFF0D2 | #FFF0D2 | their pictures |
| black | #1A1617 | #131011 | their discs |
| black_ink | #D9F0EA | #D9F0EA | mother-of-pearl pictures |
| mark | #0E4F54 | #0B4146 | targets, selection, hint, check line on the gold field |
| shade | black 58% | black 70% | behind sheets |

- Discs never rely on colour: yours have eight scallops, theirs are round with a double rim. Taken discs keep their rim.
- Last move: small corner ticks on both points. Selected: lifted with a ring. Targets: dot on empty, ring of four arcs on a capture. Hint: dashed ring on piece and point, and a dashed line between. Check: dashed line from the checker to the general, and a ring round the general. Blocked: a bar across the blocking piece, hollow dots on the lost points. Screen: an arc from cannon to target passing over the screen, a small dot at the top.
- Gold field: fine horizontal brushing and a soft light from the upper left, drawn once to a texture. River: three layers of long uneven wave strokes and a few pearl flecks, still. No text on the river.

## Motion and sound
Slide 0.16 s with a soft click. **Signature: into the river** (0.5 s): a taken piece tips off its point, shrinks, drops into the water with two widening rings and settles in its stack. Checkmate: lines are drawn to every escape point one after another (1.2 s, skippable). Reduce motion: everything at once. State never waits for animation.

## Copy voice
A calm ferryman. Short, concrete, never "wrong". "Horse: one straight, one diagonal." "Something stands on its leg." "The cannon needs one piece to jump over." "The generals would face each other." Sentence case. "Xiangqi" appears once in "?".

## Text on the play screen
Name or number, one sentence of at most 14 words, three button words. Everything else is behind "?".

## Help sheet
Three illustrated steps (pieces stand on crossings; what blocks a horse; how a cannon takes). Key of every mark. All seven pieces with their moves and their Chinese characters. "Why?" for the last hint. Rules notes: facing generals, repeats, 60 quiet moves each, 400 moves, no legal move loses, chasing not judged.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. The lines have not been read by a person.

## Icon direction
One cinnabar lacquer disc with eight scallops, seen from above, half in dark teal water, two ripples round it; a gold inlaid horse's head in the middle. No text, no characters.

## Screenshot story
1 pieces you can read (a horse lifted, its leg blocked) 2 checkmate explained 3 the cannon jumps its screen 4 a whole game, taken pieces in the river 5 a wrong move answered 6 sixty crossings 7 letters, dusk, larger text 8 Chinese characters.

## Data
No account, ads, purchases or online play. The game is saved on the device. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Online play, ranks, clocks, streaks, game records from other people, opening books, a strength claim, health claims, judging perpetual chases, any piece art from an existing set or app.
