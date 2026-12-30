# Turncoat Shogi — design brief

Store name **Turncoat Shogi: Japanese Chess**; bundle and package `com.streamentry.turncoatshogi`; version 1.0.0, build 1. Idea IR-025. **Demand not validated. Age fit not validated.**

Skills loaded: `gamedev:puzzle` (solver first, one answer, undo by replay), `gamedev:game-ui-ux` (focus inside sheets, safe area, events not polling).

## Brief
- **Player and job.** An adult of 40 or older who plays or once played chess, is curious about shogi, cannot read Japanese, and wants to learn it alone and offline without being crushed.
- **Search phrase.** "shogi offline" (US, en-US); second "japanese chess". Search volume: unknown.
- **Recurring complaints.** App Store US, GB and JP, read through Apple's public review feed on 2026-12-30, first page per country. Counts are low reviews (1 to 3 stars) among those read, not a rate.

| App | US ratings | Read / low | What the low reviews say |
|---|---|---|---|
| Shogi (525195399) | 539 at 4.62 | 76 / 29 | "no English language mode", pieces cannot be read |
| Classic Shogi Game | 158 at 4.42 | 86 / 54 | full-screen ads after every game; the offline app demanded an update with no internet; crashes |
| Shogi Wars | 137 at 4.74 | 63 / 44 | no English; opponents far too strong |
| PiyoShogi | 127 at 4.79 | 68 / 14 | needs Japanese and prior knowledge |
| A guide to Shogi | 93 at 4.47 | 59 / 15 | no English although the listing says so; long ads |
| Shogi (TM) | 86 at 4.5 | 5 / 4 | "Too small to read iPhone 12"; too easy at the top level |
| Shogi for beginners | 19 at 3.47 | 17 / 11 | no English; does not say when you are in check |

First result for "shogi offline": Offline Shogi, 0 ratings. Several new shogi apps appeared in autumn 2026, so the field is getting fuller.
- **Our intended advantage (hypothesis, untested).** (1) Pieces a chess player can read, with their moves stitched on them. (2) Tap a piece and one sentence says how it moves. (3) Check is drawn as a chalk line from the piece that gives it. (4) At checkmate every escape square shows what covers it. (5) A small 5x5 table with large squares.
- **Where we trail:** strength of the computer, online play, game records, opening study, ratings, any player evidence.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand; fold into a board-game suite.
- **Standalone or suite.** No game of ours has these rules. Closest: Chess Puzzles Table (chess, puzzles only). Risk, stated plainly: Apple rejected some of our games under 4.3(a) on 2026-12-16.

## Design thesis
A tailor's table. The board is blue-grey flannel ruled with tailor's chalk. Pieces are small coats: camel wool for you, charcoal for the other side. **Take a piece and it turns its coat**: it spins round, changes from charcoal to camel and drops in your pocket, ready to be worn again on your side. **Promote a piece and it is turned inside out**, showing a crimson silk lining.

**Unconventional choice: the moves are stitched on the coat.** Each piece carries short chalk stitches at its edge in every direction it can go: a dot for one step, an arrow for a run. Nobody has to memorise eight characters before the first move.

**Recognisable with name and colour hidden:** five-sided coats all pointing at each other, stitches round their edges, a pocket with a seam above and below the board.

## Rules as built (`scripts/rules.gd`)
Two boards share one rule set. **Full table** 9x9 with all pieces, last three rows are the turning zone. **Small table** 5x5 (minishogi): king, gold, silver, bishop, rook, pawn each; the last row is the turning zone.
- You (side 0) sit at the bottom and move up. Side 0 moves first, except with a head start: then the other side, which plays without a rook, a bishop or both, moves first.
- Moves: king one step any way; gold one step, not diagonally back; silver one step forward or diagonal; knight two forward and one sideways, jumping; lance any distance forward; pawn one step forward, and it captures the same way; rook any distance straight; bishop any distance diagonally.
- Turned over: pawn, lance, knight and silver move as gold; rook adds one step diagonally; bishop adds one step straight. King and gold do not turn.
- A piece may turn when its move starts or ends in the zone. It must turn when it could never move again (pawn or lance on the last row, knight on the last two).
- A taken piece goes to the taker's pocket, unturned. On a turn you may put one pocket piece on any empty square instead of moving. Not allowed: a second unturned pawn of yours on the same file; a square from which it could never move; a pawn put down to give checkmate at once.
- A move that leaves your own king open to capture is not allowed.
- **End.** The side to move with no legal move loses, in check or not. The same position with the same pockets and the same side to move for the fourth time is a draw, unless one side gave check on every one of its moves since the first of the four; that side loses. A game that reaches 500 moves is a draw. There is no entering-king rule; "?" says so.

### Code contract: rules.gd (static, pure, `extends RefCounted`)
Square `p = row*n + col`, row 0 at the top. Piece `v`: 0 empty, else `type | side<<4`. Types PAWN 1, LANCE 2, KNIGHT 3, SILVER 4, GOLD 5, BISHOP 6, ROOK 7, KING 8; turned over = type+8 (9, 10, 11, 12, 14, 15). Move `m`: `to | from<<7 | turn<<14`; a drop has `from = 81 + type` (82..88).
```
new_game(n:int, head:int=0) -> Dictionary   # head 0 none, 1 no bishop, 2 no rook, 3 neither (removed from side 1)
from_position(n, board:Array, hand0:Array[8], hand1:Array[8], turn:int) -> Dictionary
  # state: {"n","head","board":PackedInt32Array,"hands":[PackedInt32Array(8),PackedInt32Array(8)] (index = type),
  #         "turn","log":Array[int],"keys":Dictionary,"over":"" | "mate" | "stuck" | "repeat" | "perpetual" | "long","winner":-1|0|1}
from_sfen(n, text:String) -> Dictionary     # board, turn, hands; for tests
move(from,to,turn_over:bool=false) -> int ; drop(type,to) -> int
to_of(m) ; from_of(m) ; type_of_drop(m) (0 if not a drop) ; turns(m) -> bool
legal_moves(st) -> Array[int]               # full legality incl. pawn-drop mate
pseudo_moves(board, hands, n, turn) -> PackedInt32Array   # fast, for ai.gd and problems.gd
apply_fast(board, hands, m, turn) -> int    # mutates in place, returns captured v ; undo_fast(board, hands, m, turn, captured)
attacked(board, n, p, by:int) -> bool ; in_check(board, n, side) -> bool ; king_square(board, side) -> int
targets(st, from) -> Array[int]             # legal destinations of a piece, or of 81+type from the pocket
why_not(st, from, to) -> String             # "" legal | "over" | "reach" | "own" | "open" (own king open) | "file" (second pawn) | "stuck" | "pawn_mate"
turn_choice(st, from, to) -> String         # "no" | "may" | "must"
play(st, m) -> Dictionary                   # new state; the SAME object unchanged if not legal; never mutates st
replay(n, head, log:Variant) -> Dictionary  # {} if anything is not legal; accepts JSON floats
checkers(st) -> Array[int]                  # squares of pieces that attack the king of the side to move
mate_reasons(st) -> Array                   # for a mated king: [{"p":square,"kind":"covered"|"own"|"off","by":[squares]}] for its neighbours on the board
steps(type) -> Array of [dc, dr, slides:bool] for side 0 (dr -1 is forward); knights [±1,-2,false]
unturned(type) -> int
```

## The computer (`scripts/ai.gd`)
```
const LEVELS=["gentle","fair","steady","sharp"]
class Search: var cancel:=false ; var nodes:=0
choose(st, level, rng, search, budget:=0) -> int     # a legal move, or -1 when none. budget 0 = the level's own
hint(st, search, budget:=0) -> {"m":int,"kind":"mate"|"take"|"safe"|"check"|"turn"|"look"}
```
- One ladder, measured in 40 games on the small table from each of two seed sets against "casual", a fixed test player who takes a mate in one, takes what is unprotected and saves what is attacked: casual wins 35 and 35 against Mabel, 22 and 16 against Hugo, 4 and 5 against Arlo. Against people: not measured.
- **Mabel (gentle)** a beginner. On half her moves she plays like Hugo; on the others she likes to go forward and take things, overlooks threats to her own pieces and forgets her pocket. She gives a mate in one about half the time.
- **Hugo (fair)** knows the moves: one ply and an exchange check. One move in ten is Arlo's.
- **Arlo (steady)** two plies plus an exchange check; one move in five is Hugo's. Always takes a mate in one. Beat Hugo in 17 of 20.
- **A head start** makes the computer lose its grip rather than hand over the win: without rook and bishop Arlo won 7 of 24 games against Hugo, with them 21; most of the others were not decided within 200 moves.
- **Freya (sharp)** alpha-beta, iterative deepening, move ordering, quiescence on captures, a **fixed node budget** so the answer is the same on every phone; on a thread. Aim: at most 2 s a move on the build machine (Apple M4). A clock of 6 s is only a safety net.
- Same game number and same log give the same answer.
- Hint kinds are facts checked on the board. We never call Freya strong; she is a beginner's sparring partner.

## Small knots: 60 (`scripts/problems.gd`)
5x5 board, large squares. You move first and **every one of your moves must give check**; the other side tries everything, including pieces from its pocket. Six chapters of ten, any order, nothing locked. **Exactly one first move works** (a piece moved with and without turning over counts as two moves), proven by `tools/knots.c`, again by `tools/verify_problems.py` (separate code) and again in the game's tests. You have no king in a knot; the other side has one.

| # | Chapter | Promise |
|---|---|---|
| 0 | First fittings | Checkmate in one move |
| 1 | From the pocket | Checkmate in one: only a pocket piece does it |
| 2 | Turned over | Checkmate in one: a check that fails without turning over; or a silver that must stay as it is, because turned over it loses the check or the mate |
| 3 | Two moves | Checkmate by your second move |
| 4 | Give one up | By your second move; the first puts a piece where it can be taken, and taking it is one of the answers |
| 5 | Three moves | Checkmate by your third move |

A wrong check is answered on the board by the reply that defeats it, and one sentence says how: the king steps out, the piece is taken, or something is put in between. Undo takes both back. A move that is not a check is refused with the reason. Nothing is counted against you. Own seeded generator (`tools/make_problems.py` with `tools/knots.c`: thousands of candidates, the least cluttered and most varied sixty kept), none from a book, site or app; no two alike, mirrored ones included. No spare pieces that do nothing.
```
const LIST := [{"chapter":int,"board":[25 ints],"hand":[8 ints],"their":[8 ints],"n":moves}, …]
count() ; chapter_of(i) ; start(i)->state ; replay(i, log)->state or {}
status(i, st) -> "play" | "solved" | "failed"
works(i, st, m) -> bool                     # m keeps the shortest forced mate within the moves left
answer(i, st) -> int                        # their reply: longest defence, or the one that gets away
hint(i, st) -> int                          # the move that works, or -1
why_failed(i, st_before_reply, reply) -> "step" | "take" | "block"
```

## First 30 seconds
First launch opens on First fittings 1: their king on the top edge, your gold in the pocket, your pawn in front of him. "Put the gold in front of the king." Two taps and it is checkmate, with the escape squares explained. After three fittings the button "Play Mabel" appears; it opens the **small table**. With a game in progress it says "Keep playing".

## Touch
Tap a piece: it lifts, its squares get chalk dots, the sentence says how it moves. Tap a square to go there. Tap another of your pieces to change. Tap it again to put it down. A pocket piece works the same way. Dragging works too. When turning over is optional, two large faces appear over the sentence: "Turn over" and "Keep". A refused tap says why. Undo against the computer takes back your move and its reply, any time before the game is over.

## Layout
Header (name or knot number, "?", Menu). Their pocket. Board, full width. Your pocket. Sentence (two lines reserved). Actions: Undo, Hint, Next (New game in a game). Pockets are one row with a stitched seam; each held type is one 44 px target with a count. Nothing scrolls at 375x600, 375x667 and 414x896; squares are never under 36 px on the full table (30 with Larger text in the languages with the longest words) or 56 px on the small one. A tap picks the nearest square.

## Visual system
- **Type.** Vollkorn 700 for name, headings, numbers and letter faces; Commissioner 500/700 for the rest. SIL OFL. No other game here pairs them. 16 px floor, 18 px running text.
- **Faces** (Menu): *Pictures* (default: crown, bar, crescent, horse head, spear, pawn, tower, bishop's mitre — our own drawings), *Letters* (K G S N L P R B), *Japanese* (one character: 王 金 銀 桂 香 歩 飛 角; turned over と 杏 圭 全 龍 馬). "Stitched moves" can be switched off.

| Token | Day | Dusk | Use |
|---|---|---|---|
| ground | #E4E9EC | #1B2230 | page, pattern paper |
| panel | #D3DBE1 | #273142 | pockets, sheets |
| ink | #1C2430 | #EEF2F5 | text |
| soft | #46525F | #B9C4CF | second text |
| leaf | #A3203A | #F29AA6 | primary button (the lining) |
| on_leaf | #FFF6F2 | #2A0A12 | text on it |
| guide | #9AA7B3 | #4A586B | hairlines |
| cloth | #567796 | #4C6C8B | board |
| cloth_edge | #2C4159 | #1E2E42 | board edge |
| chalk | #F4F9FC | #EAF2F8 | ruled lines (drawn at 45 %), dots, check line |
| camel | #F0D3A0 | #E8C78B | your coats |
| camel_ink | #2E1D0C | #2A1A0A | emblem, stitches on camel |
| charcoal | #1B1F26 | #10131A | their coats |
| charcoal_ink | #F2EBDD | #F2EBDD | emblem, stitches on charcoal |
| lining | #9E1B34 | #96192F | turned-over face |
| lining_ink | #FFF1E4 | #FFF1E4 | emblem on the lining |
| shade | black 58% | black 70% | behind sheets |

- A coat never relies on colour: yours point up, theirs down; charcoal coats have a light edge stitch. A turned-over piece has the lining as its face and its owner's cloth as a wide border, a light hairline between the two (crimson on charcoal is only 2.1:1), and an added collar notch.
- Last move: corner stitches on both squares. Selected: lifted with a chalk outline. Targets: dot on empty, corner brackets on a capture. Hint: dashed chalk outline on piece and square. Check: dashed chalk line from the checker to the king, and a ring round the king.
- Flannel: fine diagonal weave and soft light from the upper left, drawn once to a texture. Ground: pattern paper with sparse small crosses.

## Motion and sound
Slide 0.16 s with a soft cloth thud. **Signature: turning the coat** (0.45 s): a taken piece lifts, spins half round while its cloth changes colour, and lands in the pocket. Turning over (0.25 s): the piece flips on its long axis and shows the lining. Checkmate: chalk lines are drawn to every escape square one after another (1.2 s, skippable). Reduce motion: everything at once. State never waits for animation.

## Copy voice
A dry, kind tailor. Short, concrete, never "wrong". "Silver: one step, forward or diagonal." "The king steps out to the left." "Your king would be open there." "That file already has a pawn of yours." Sentence case. Japanese words appear once, behind "?".

## Text on the play screen
Name or number, one sentence of at most 14 words, three button words, pocket counts. Everything else is behind "?".

## Help sheet
Three illustrated steps (move by the stitches; take a piece and it joins you; turn over in the far rows). Key of every mark. All eight pieces with their moves, and their turned-over moves. "Why?" for the last hint. Rules notes: two pawns, pawn mate, repeats, 500 moves, no entering-king rule. Japanese names once.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. The lines have not been read by a person.

## Icon direction
One camel wool coat-piece, five-sided, seen from above on blue flannel, its lower corner folded back to show a crimson silk lining; chalk stitches round the edge; a horn button in the middle. No text, no characters.

## Screenshot story
1 pieces you can read (a rook lifted on the small table) 2 checkmate explained 3 turning a piece over 4 the full table 5 a wrong move answered 6 sixty knots 7 letters, dusk, larger text 8 taken pieces in the pocket.

## Data
No account, ads, purchases or online play. The game is saved on the device. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Online play, ranks, clocks, streaks, game records from other people, opening books, a strength claim, health claims, any piece art from an existing set or app.
