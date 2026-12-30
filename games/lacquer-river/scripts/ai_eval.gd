extends RefCounted
## Evaluation for ai.gd: material, a few small positional habits, a static exchange on one point,
## facts about a move for hints, and the beginner helpers. Pure: nothing passed in is changed.
## Units are points. Boards are the rules' 9 by 10 arrays; side 0 sits at the bottom (rows 7 to 9).

const R = preload("res://scripts/rules.gd")

## By type: 0 empty, 1 general (not valued in points), 2 advisor, 3 elephant, 4 horse, 5 rook, 6 cannon, 7 soldier.
const VALUE := [0, 0, 200, 200, 420, 950, 460, 100]
## A soldier that has crossed the river is worth twice as much.
const SOLDIER_CROSSED := 200
const COLS := 9
const ROWS := 10
const POINTS := 90
## Stands in for a general when it is the attacker of an exchange: it recaptures last, if at all.
const GENERAL_AS_ATTACKER := 10000


static func value_at(v: int, p: int) -> int:
	if v == 0:
		return 0
	var t := v & 15
	if t == R.SOLDIER and crossed(p, v >> 4):
		return SOLDIER_CROSSED
	return VALUE[t]


## Rows still to go towards the far edge, counted from the owner's home edge (0 at home, 9 at the far edge).
@warning_ignore("integer_division")
static func advance(p: int, owner: int) -> int:
	var row := p / COLS
	return (ROWS - 1 - row) if owner == 0 else row


## A point across the river from the owner's side.
static func crossed(p: int, owner: int) -> bool:
	return advance(p, owner) >= 5


## Score for side to move: positive is good for side. Symmetric in the two sides.
static func evaluate(board: PackedInt32Array, side: int) -> int:
	var s := 0
	for p in POINTS:
		var v: int = board[p]
		if v == 0 or (v & 15) == R.GENERAL:
			continue
		var owner := v >> 4
		var part := value_at(v, p) + position(board, v, p)
		s += part if owner == side else -part
	return s


## Small positional habits: horses and rooks active, a cannon with a screen, soldiers forward and central
## once across, advisors and elephants kept at home.
@warning_ignore("integer_division")
static func position(board: PackedInt32Array, v: int, p: int) -> int:
	var t := v & 15
	var owner := v >> 4
	var f := advance(p, owner)
	var col := p % COLS
	var across := crossed(p, owner)
	if t == 7:  # soldier
		if across:
			return 30 + (4 - absi(col - 4)) * 3
		return f * 2
	if t == 4:  # horse
		var s := 0
		if f >= 2:
			s += 10
		if col >= 2 and col <= 6:
			s += 4
		return s
	if t == 5:  # rook
		var r := 0
		if f >= 1:
			r += 10
		if across:
			r += 10
		return r
	if t == 6:  # cannon
		var c := 0
		if f >= 1:
			c += 8
		if across:
			c += 6
		if has_screen(board, p):
			c += 8
		return c
	if t == 2 or t == 3:  # advisor, elephant
		return 8 if f <= 2 else 0
	return 0


## True when some other piece shares the cannon's file: a screen to jump from.
static func has_screen(board: PackedInt32Array, p: int) -> bool:
	var col := p % COLS
	for r in ROWS:
		var q := r * COLS + col
		if q != p and board[q] != 0:
			return true
	return false


## Best material the side to move can win by capturing on q, in exchange order (swap-off), never negative.
static func see(board: PackedInt32Array, q: int, side: int) -> int:
	var victim := value_at(board[q], q)
	if victim == 0:
		return 0
	var m := cheapest(board, q, side)
	if m < 0:
		return 0
	var after := board.duplicate()
	R.apply_fast(after, m)
	return maxi(0, victim - see(after, q, 1 - side))


## The capture on q by side with the least valuable piece, or -1.
static func cheapest(board: PackedInt32Array, q: int, side: int) -> int:
	var best := -1
	var best_v := 1 << 30
	for m in R.pseudo_moves(board, side, true):
		if R.to_of(m) != q:
			continue
		var fr := R.from_of(m)
		var av := GENERAL_AS_ATTACKER if (board[fr] & 15) == R.GENERAL else value_at(board[fr], fr)
		if av < best_v:
			best_v = av
			best = m
	return best


## Points of side's own pieces (not the general) that the foe can take and gain by it.
static func hanging(board: PackedInt32Array, side: int) -> int:
	var total := 0
	for p in POINTS:
		var v: int = board[p]
		if v == 0 or (v >> 4) != side or (v & 15) == R.GENERAL:
			continue
		if R.attacked(board, p, 1 - side):
			total += see(board, p, 1 - side)
	return total


# ---------------------------------------------------------------- facts about a move

## One kind per move, the first that holds: "mate", "take", "safe", "check", else "look".
## Each one is a fact about the board: mate ends the game in the mover's favour; take wins material
## after the best recapture; safe leaves check or saves a hanging piece; check gives check.
static func kind_of(st: Dictionary, m: int) -> String:
	if m < 0 or st.over != "":
		return "look"
	var side: int = st.turn
	var nxt: Dictionary = R.play(st, m)
	if nxt.over == "mate" and nxt.winner == side:
		return "mate"
	var b: PackedInt32Array = st.board.duplicate()
	var to := R.to_of(m)
	var victim := value_at(b[to], to)
	var hang_before := hanging(b, side)
	var was_check := R.in_check(b, side)
	R.apply_fast(b, m)
	if victim > 0 and victim > see(b, to, 1 - side):
		return "take"
	if (was_check and not R.in_check(b, side)) or hanging(b, side) < hang_before:
		return "safe"
	if R.in_check(b, 1 - side):
		return "check"
	return "look"


# ---------------------------------------------------------------- beginner helpers

## Legal moves that give check (the foe's general is in check after them).
static func checks(board: PackedInt32Array, side: int, legal: Array) -> Array:
	var out: Array = []
	for m in legal:
		var cap := R.apply_fast(board, m)
		if R.in_check(board, 1 - side):
			out.append(m)
		R.undo_fast(board, m, cap)
	return out


## A move that takes a piece of side's own which the foe attacks, to a point the foe does not attack,
## or -1. Chosen at random among such moves.
static func escape(board: PackedInt32Array, side: int, legal: Array, rng: RandomNumberGenerator) -> int:
	var options: Array = []
	for m in legal:
		var fr := R.from_of(m)
		if (board[fr] & 15) == R.GENERAL or not R.attacked(board, fr, 1 - side):
			continue
		var cap := R.apply_fast(board, m)
		var safe := not R.attacked(board, R.to_of(m), 1 - side)
		R.undo_fast(board, m, cap)
		if safe:
			options.append(m)
	if options.is_empty():
		return -1
	return options[rng.randi_range(0, options.size() - 1)]


## True when, after side plays m, the foe has a reply that leaves side with no legal move (a checkmate
## or a stuck side, both lost). Board-level and cheap: it undoes every move it makes.
static func allows_mate(board: PackedInt32Array, m: int, side: int) -> bool:
	var b: PackedInt32Array = board.duplicate()
	var cap := R.apply_fast(b, m)
	var foe := 1 - side
	var found := false
	for r in R.pseudo_moves(b, foe, false):
		var cap2 := R.apply_fast(b, r)
		var legal_foe := not R.in_check(b, foe)
		if legal_foe and not side_has_legal(b, side):
			found = true
		R.undo_fast(b, r, cap2)
		if found:
			break
	R.undo_fast(b, m, cap)
	return found


## True when side has at least one legal move on b.
static func side_has_legal(b: PackedInt32Array, side: int) -> bool:
	for m in R.pseudo_moves(b, side, false):
		var cap := R.apply_fast(b, m)
		var ok := not R.in_check(b, side)
		R.undo_fast(b, m, cap)
		if ok:
			return true
	return false
