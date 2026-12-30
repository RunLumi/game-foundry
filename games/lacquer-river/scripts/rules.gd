extends RefCounted
## Pure rules for Lacquer River (Xiangqi). Static only, no nodes, no randomness.
## Spec: DESIGN.md "Rules as built" and "Code contract: rules.gd".
## Point p = row * 9 + col, row 0 at the top. Piece v = type | side << 4 (0 = empty).
## Move m = to | from << 7. Side 0 (cinnabar) sits at the bottom and moves up.

const COLS := 9
const ROWS := 10
const POINTS := 90
const GENERAL := 1
const ADVISOR := 2
const ELEPHANT := 3
const HORSE := 4
const ROOK := 5
const CANNON := 6
const SOLDIER := 7
const MOVE_LIMIT := 400
const QUIET_LIMIT := 120
const REPEATS := 3
const START_ROW_BACK := [ROOK, HORSE, ELEPHANT, ADVISOR, GENERAL, ADVISOR, ELEPHANT, HORSE, ROOK]

## Step directions for rays: up, down, left, right. Entry is the neighbour point or -1 off the board.
static var NB: PackedInt32Array = _tbl(0)
## Leaper forward targets by (side * 8 + type) * 90 + p: count, then 8 slots of target and blocker (-1 none).
static var LN: PackedInt32Array = _tbl(1)
static var LT: PackedInt32Array = _tbl(2)
static var LB: PackedInt32Array = _tbl(3)
## Reverse leaper sources: for a target point, which points attack it, with their blocker.
static var RN: PackedInt32Array = _tbl(4)
static var RS: PackedInt32Array = _tbl(5)
static var RB: PackedInt32Array = _tbl(6)


static func _tbl(i: int) -> PackedInt32Array:
	return _build_tables()[i]


## Builds every lookup table once. Returns [NB, LN, LT, LB, RN, RS, RB].
static func _build_tables() -> Array:
	var nb := PackedInt32Array()
	nb.resize(4 * POINTS)
	for p in POINTS:
		var r: int = p / COLS
		var c: int = p % COLS
		nb[p] = p - COLS if r > 0 else -1
		nb[POINTS + p] = p + COLS if r < ROWS - 1 else -1
		nb[2 * POINTS + p] = p - 1 if c > 0 else -1
		nb[3 * POINTS + p] = p + 1 if c < COLS - 1 else -1
	var ln := PackedInt32Array()
	ln.resize(16 * POINTS)
	var lt := PackedInt32Array()
	lt.resize(16 * POINTS * 8)
	var lb := PackedInt32Array()
	lb.resize(16 * POINTS * 8)
	lb.fill(-1)
	for side in 2:
		for p in POINTS:
			_add_leaps(side, p, ln, lt, lb)
	var rn := PackedInt32Array()
	rn.resize(16 * POINTS)
	var rs := PackedInt32Array()
	rs.resize(16 * POINTS * 8)
	var rb := PackedInt32Array()
	rb.resize(16 * POINTS * 8)
	rb.fill(-1)
	for side in 2:
		for t in range(1, 8):
			for p in POINTS:
				_add_reverse(side * 8 + t, p, ln, lt, lb, rn, rs, rb)
	return [nb, ln, lt, lb, rn, rs, rb]


@warning_ignore("integer_division")
static func _add_leaps(side: int, p: int, ln: PackedInt32Array, lt: PackedInt32Array, lb: PackedInt32Array) -> void:
	var r: int = p / COLS
	var c: int = p % COLS
	for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		var tr: int = r + d[0]
		var tc: int = c + d[1]
		if _in_palace(side, tr, tc):
			_push(side * 8 + GENERAL, p, tr * COLS + tc, -1, ln, lt, lb)
	for d in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
		var tr: int = r + d[0]
		var tc: int = c + d[1]
		if _in_palace(side, tr, tc):
			_push(side * 8 + ADVISOR, p, tr * COLS + tc, -1, ln, lt, lb)
		var er: int = r + 2 * d[0]
		var ec: int = c + 2 * d[1]
		if er >= 0 and er < ROWS and ec >= 0 and ec < COLS and _own_side(side, er):
			_push(side * 8 + ELEPHANT, p, er * COLS + ec, (r + d[0]) * COLS + c + d[1], ln, lt, lb)
	for d in [[-2, -1], [-2, 1], [2, -1], [2, 1], [-1, -2], [1, -2], [-1, 2], [1, 2]]:
		var tr: int = r + d[0]
		var tc: int = c + d[1]
		if tr >= 0 and tr < ROWS and tc >= 0 and tc < COLS:
			var lr: int = r + (signi(d[0]) if absi(d[0]) == 2 else 0)
			var lc: int = c + (signi(d[1]) if absi(d[1]) == 2 else 0)
			_push(side * 8 + HORSE, p, tr * COLS + tc, lr * COLS + lc, ln, lt, lb)
	var fwd: int = -1 if side == 0 else 1
	var fr: int = r + fwd
	if fr >= 0 and fr < ROWS:
		_push(side * 8 + SOLDIER, p, fr * COLS + c, -1, ln, lt, lb)
	if _crossed(side, r):
		for dc in [-1, 1]:
			if c + dc >= 0 and c + dc < COLS:
				_push(side * 8 + SOLDIER, p, r * COLS + c + dc, -1, ln, lt, lb)


static func _push(tk: int, p: int, q: int, blocker: int, ln: PackedInt32Array, lt: PackedInt32Array, lb: PackedInt32Array) -> void:
	var idx: int = tk * POINTS + p
	var k: int = ln[idx]
	lt[idx * 8 + k] = q
	lb[idx * 8 + k] = blocker
	ln[idx] = k + 1


static func _add_reverse(tk: int, src: int, ln: PackedInt32Array, lt: PackedInt32Array, lb: PackedInt32Array, rn: PackedInt32Array, rs: PackedInt32Array, rb: PackedInt32Array) -> void:
	var idx: int = tk * POINTS + src
	for k in ln[idx]:
		var target: int = lt[idx * 8 + k]
		var ridx: int = tk * POINTS + target
		var j: int = rn[ridx]
		rs[ridx * 8 + j] = src
		rb[ridx * 8 + j] = lb[idx * 8 + k]
		rn[ridx] = j + 1


static func _in_palace(side: int, r: int, c: int) -> bool:
	if c < 3 or c > 5:
		return false
	return (r >= 7 and r <= 9) if side == 0 else (r >= 0 and r <= 2)


static func _own_side(side: int, r: int) -> bool:
	return r >= 5 if side == 0 else r <= 4


static func _crossed(side: int, r: int) -> bool:
	return r <= 4 if side == 0 else r >= 5


static func side_of(v: int) -> int:
	return v >> 4


static func type_of(v: int) -> int:
	return v & 15


static func move(from: int, to: int) -> int:
	return to | (from << 7)


static func to_of(m: int) -> int:
	return m & 127


static func from_of(m: int) -> int:
	return m >> 7


## Start position with an optional head start (0 none, 1 side 1 without its left horse, 2 without its
## left rook, 3 without both). With a head start side 1 moves first.
static func new_game(head: int = 0) -> Dictionary:
	var h: int = clampi(head, 0, 3)
	var board := PackedInt32Array()
	board.resize(POINTS)
	for c in COLS:
		board[c] = START_ROW_BACK[c] | (1 << 4)
		board[81 + c] = START_ROW_BACK[c]
	for c in [1, 7]:
		board[18 + c] = CANNON | (1 << 4)
		board[63 + c] = CANNON
	for c in [0, 2, 4, 6, 8]:
		board[27 + c] = SOLDIER | (1 << 4)
		board[54 + c] = SOLDIER
	if h & 1:
		board[1] = 0
	if h & 2:
		board[0] = 0
	var turn: int = 1 if h != 0 else 0
	return _state(board, turn, h, [], 0)


## Builds a state from a board of 90 values, or {} if it is not a legal starting point.
static func from_position(board: Array, turn: int) -> Dictionary:
	if board.size() != POINTS or (turn != 0 and turn != 1):
		return {}
	var b := PackedInt32Array()
	b.resize(POINTS)
	for p in POINTS:
		var v: Variant = board[p]
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			return {}
		b[p] = int(v)
	return _from_board(b, turn)


static func _from_board(b: PackedInt32Array, turn: int) -> Dictionary:
	var generals := [0, 0]
	for p in POINTS:
		var v: int = b[p]
		if v == 0:
			continue
		var t: int = type_of(v)
		var s: int = side_of(v)
		if t < GENERAL or t > SOLDIER or s > 1 or v > 127:
			return {}
		if t == GENERAL:
			generals[s] += 1
	if generals[0] != 1 or generals[1] != 1 or in_check(b, 1 - turn):
		return {}
	var st := _state(b, turn, 0, [], 0)
	var gp: int = general_point(b, turn)
	if gp < 0 or legal_packed(b, turn).is_empty():
		st["over"] = "mate" if in_check(b, turn) else "stuck"
		st["winner"] = 1 - turn
	return st


## Parses "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w" (upper case = side 0).
## Returns {} for any malformed text.
static func from_fen(text: String) -> Dictionary:
	var parts: PackedStringArray = text.strip_edges().split(" ", false)
	if parts.size() < 2:
		return {}
	var rows: PackedStringArray = parts[0].split("/", false)
	if rows.size() != ROWS:
		return {}
	var b := PackedInt32Array()
	b.resize(POINTS)
	for r in ROWS:
		var c := 0
		var line: String = rows[r]
		for i in line.length():
			var ch: String = line[i]
			if ch.is_valid_int():
				c += ch.to_int()
				continue
			var v: int = _fen_piece(ch)
			if v == 0 or c >= COLS:
				return {}
			b[r * COLS + c] = v
			c += 1
		if c != COLS:
			return {}
	var turn := -1
	if parts[1] == "w":
		turn = 0
	elif parts[1] == "b":
		turn = 1
	if turn < 0:
		return {}
	return _from_board(b, turn)


static func _fen_piece(ch: String) -> int:
	var side: int = 0 if ch == ch.to_upper() else 1
	var types := {"r": ROOK, "n": HORSE, "b": ELEPHANT, "e": ELEPHANT, "a": ADVISOR, "k": GENERAL, "c": CANNON, "p": SOLDIER}
	var lower: String = ch.to_lower()
	if not types.has(lower):
		return 0
	var t: int = types[lower]
	return t | (side << 4)


static func _state(board: PackedInt32Array, turn: int, head: int, log: Array, quiet: int) -> Dictionary:
	var keys := {}
	keys[position_key(board, turn)] = [1, log.size()]
	return {
		"board": board, "turn": turn, "head": head, "log": log, "keys": keys,
		"quiet": quiet, "over": "", "winner": -1, "checks": [],
	}


static func position_key(board: PackedInt32Array, turn: int) -> String:
	return str(turn) + str(board)


static func general_point(board: PackedInt32Array, side: int) -> int:
	var want: int = GENERAL | (side << 4)
	for p in POINTS:
		if board[p] == want:
			return p
	return -1


## Pseudo-legal moves of `turn`: may leave its own general open. Captures only when asked.
static func pseudo_moves(board: PackedInt32Array, turn: int, captures_only: bool = false) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in POINTS:
		var v: int = board[p]
		if v == 0 or side_of(v) != turn:
			continue
		var t: int = type_of(v)
		if t == ROOK:
			_ray_moves(board, turn, p, false, captures_only, out)
		elif t == CANNON:
			_ray_moves(board, turn, p, true, captures_only, out)
		else:
			_leap_moves(board, turn, p, t, captures_only, out)
	return out


static func _leap_moves(board: PackedInt32Array, side: int, p: int, t: int, captures_only: bool, out: PackedInt32Array) -> void:
	var idx: int = (side * 8 + t) * POINTS + p
	for k in LN[idx]:
		var q: int = LT[idx * 8 + k]
		var b: int = LB[idx * 8 + k]
		var w: int = board[q]
		if w != 0 and side_of(w) == side:
			continue
		if b >= 0 and board[b] != 0:
			continue
		if captures_only and w == 0:
			continue
		out.append(q | (p << 7))


static func _ray_moves(board: PackedInt32Array, side: int, p: int, cannon: bool, captures_only: bool, out: PackedInt32Array) -> void:
	for d in 4:
		var q: int = NB[d * POINTS + p]
		if not cannon:
			while q >= 0:
				var w: int = board[q]
				if w == 0:
					if not captures_only:
						out.append(q | (p << 7))
				else:
					if side_of(w) != side:
						out.append(q | (p << 7))
					break
				q = NB[d * POINTS + q]
		else:
			while q >= 0 and board[q] == 0:
				if not captures_only:
					out.append(q | (p << 7))
				q = NB[d * POINTS + q]
			if q < 0:
				continue
			q = NB[d * POINTS + q]
			while q >= 0 and board[q] == 0:
				q = NB[d * POINTS + q]
			if q >= 0 and side_of(board[q]) != side:
				out.append(q | (p << 7))


## Moves the piece and returns what it took (0 if nothing). Mutates `board`.
static func apply_fast(board: PackedInt32Array, m: int) -> int:
	var from: int = from_of(m)
	var to: int = to_of(m)
	var cap: int = board[to]
	board[to] = board[from]
	board[from] = 0
	return cap


## Reverses apply_fast(board, m) given the value it took.
static func undo_fast(board: PackedInt32Array, m: int, captured: int) -> void:
	var from: int = from_of(m)
	var to: int = to_of(m)
	board[from] = board[to]
	board[to] = captured


## True when some piece of side `by` attacks point p. Works outward from p. When p holds a general,
## the enemy general on an open file counts (facing).
static func attacked(board: PackedInt32Array, p: int, by: int) -> bool:
	return _scan(board, p, by, null)


## Points of the pieces of side `by` that attack p.
static func attackers(board: PackedInt32Array, p: int, by: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	_scan(board, p, by, out)
	return out


static func _scan(board: PackedInt32Array, p: int, by: int, out: Variant) -> bool:
	var hit := false
	var pg: bool = (board[p] & 15) == GENERAL and side_of(board[p]) != by
	for d in 4:
		var q: int = NB[d * POINTS + p]
		var screens := 0
		while q >= 0:
			var w: int = board[q]
			if w != 0:
				var t: int = type_of(w)
				if side_of(w) == by:
					var direct: bool = screens == 0 and (t == ROOK or (t == GENERAL and d < 2 and pg))
					if direct or (screens == 1 and t == CANNON):
						if out == null:
							return true
						out.append(q)
						hit = true
				screens += 1
				if screens >= 2:
					break
			q = NB[d * POINTS + q]
	for t in range(GENERAL, SOLDIER + 1):
		if t == ROOK or t == CANNON:
			continue
		var idx: int = (by * 8 + t) * POINTS + p
		var want: int = t | (by << 4)
		for k in RN[idx]:
			var src: int = RS[idx * 8 + k]
			var b: int = RB[idx * 8 + k]
			if board[src] == want and (b < 0 or board[b] == 0):
				if out == null:
					return true
				out.append(src)
				hit = true
	return hit


static func in_check(board: PackedInt32Array, side: int) -> bool:
	var gp: int = general_point(board, side)
	return gp >= 0 and attacked(board, gp, 1 - side)


## True when the two generals stand on one file with nothing between them.
@warning_ignore("integer_division")
static func _facing(board: PackedInt32Array) -> bool:
	var g0: int = general_point(board, 0)
	var g1: int = general_point(board, 1)
	if g0 < 0 or g1 < 0 or g0 % COLS != g1 % COLS:
		return false
	var lo: int = mini(g0, g1) + COLS
	var hi: int = maxi(g0, g1)
	var p: int = lo
	while p < hi:
		if board[p] != 0:
			return false
		p += COLS
	return true


## Fully legal moves of `turn` on a board: pseudo moves that do not leave its general attacked
## (facing generals included). Does not look at over.
static func legal_packed(board: PackedInt32Array, turn: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var gp: int = general_point(board, turn)
	if gp < 0:
		return out
	var pm: PackedInt32Array = pseudo_moves(board, turn)
	for m in pm:
		var from: int = from_of(m)
		var to: int = to_of(m)
		var cap: int = apply_fast(board, m)
		var g: int = to if from == gp else gp
		if not attacked(board, g, 1 - turn):
			out.append(m)
		undo_fast(board, m, cap)
	return out


static func legal_moves(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if String(st.over) != "":
		return out
	var board: PackedInt32Array = st.board
	for m in legal_packed(board, st.turn):
		out.append(m)
	return out


static func targets(st: Dictionary, from: int) -> Array[int]:
	var out: Array[int] = []
	for m in legal_moves(st):
		if from_of(m) == from:
			out.append(to_of(m))
	return out


static func _in_range(p: int) -> bool:
	return p >= 0 and p < POINTS


@warning_ignore("integer_division")
static func _between(board: PackedInt32Array, from: int, to: int) -> int:
	var dr: int = to / COLS - from / COLS
	var dc: int = to % COLS - from % COLS
	var step: int = signi(dr) * COLS + signi(dc)
	var n := 0
	var p: int = from + step
	while p != to:
		if board[p] != 0:
			n += 1
		p += step
	return n


## Reason a piece of the side to move could not make this move, or "" when it is legal.
@warning_ignore("integer_division")
static func why_not(st: Dictionary, from: int, to: int) -> String:
	if String(st.over) != "":
		return "over"
	if not _in_range(from) or not _in_range(to) or from == to:
		return "reach"
	var board: PackedInt32Array = st.board
	var turn: int = st.turn
	var v: int = board[from]
	if v == 0 or side_of(v) != turn:
		return "own"
	if board[to] != 0 and side_of(board[to]) == turn:
		return "own"
	var geo: String = _geometry(board, turn, from, to, type_of(v))
	if geo != "":
		return geo
	var nb := board.duplicate()
	apply_fast(nb, move(from, to))
	if _facing(nb):
		return "facing"
	var gp: int = general_point(nb, turn)
	if gp >= 0 and attacked(nb, gp, 1 - turn):
		return "open"
	return ""


@warning_ignore("integer_division")
static func _geometry(board: PackedInt32Array, side: int, from: int, to: int, t: int) -> String:
	var fr: int = from / COLS
	var fc: int = from % COLS
	var tr: int = to / COLS
	var tc: int = to % COLS
	var dr: int = tr - fr
	var dc: int = tc - fc
	var adr: int = absi(dr)
	var adc: int = absi(dc)
	if t == GENERAL:
		if adr + adc != 1:
			return "reach"
		return "" if _in_palace(side, tr, tc) else "palace"
	if t == ADVISOR:
		if adr != 1 or adc != 1:
			return "reach"
		return "" if _in_palace(side, tr, tc) else "palace"
	if t == ELEPHANT:
		if adr != 2 or adc != 2:
			return "reach"
		if not _own_side(side, tr):
			return "river"
		var eye: int = (fr + signi(dr)) * COLS + fc + signi(dc)
		return "eye" if board[eye] != 0 else ""
	if t == HORSE:
		if not ((adr == 2 and adc == 1) or (adr == 1 and adc == 2)):
			return "reach"
		var leg: int = (fr + signi(dr)) * COLS + fc if adr == 2 else fr * COLS + fc + signi(dc)
		return "leg" if board[leg] != 0 else ""
	if t == ROOK or t == CANNON:
		if dr != 0 and dc != 0:
			return "reach"
		var n: int = _between(board, from, to)
		if t == ROOK:
			return "between" if n > 0 else ""
		if board[to] == 0:
			return "between" if n > 0 else ""
		return "" if n == 1 else "screen"
	if t == SOLDIER:
		var fwd: int = -1 if side == 0 else 1
		if dr == fwd and dc == 0:
			return ""
		if dr == 0 and adc == 1 and _crossed(side, fr):
			return ""
		return "reach"
	return "reach"


## Applies a move if legal. Returns a new state, or the same object unchanged when refused.
static func play(st: Dictionary, m: int) -> Dictionary:
	var from: int = from_of(m)
	var to: int = to_of(m)
	if why_not(st, from, to) != "":
		return st
	var board: PackedInt32Array = st.board.duplicate()
	var captured: int = board[to]
	apply_fast(board, move(from, to))
	var turn: int = st.turn
	var nt: int = 1 - turn
	var log: Array[int] = []
	log.assign(st.log)
	log.append(move(from, to))
	var gave: bool = in_check(board, nt)
	var checks: Array[int] = []
	checks.assign(st.checks)
	checks.append(1 if gave else 0)
	var quiet: int = 0 if captured != 0 else int(st.quiet) + 1
	var keys: Dictionary = st.keys.duplicate()
	var key: String = position_key(board, nt)
	var seen: Array = keys.get(key, [0, 0])
	var count: int = int(seen[0]) + 1
	var first_at: int = log.size() if count == 1 else int(seen[1])
	keys[key] = [count, first_at]
	var out := {
		"board": board, "turn": nt, "head": st.head, "log": log, "keys": keys,
		"quiet": quiet, "over": "", "winner": -1, "checks": checks,
	}
	_settle(out, count, first_at)
	return out


static func _settle(s: Dictionary, count: int, first_at: int) -> void:
	var board: PackedInt32Array = s.board
	var turn: int = s.turn
	var log: Array = s.log
	if legal_packed(board, turn).is_empty():
		s["over"] = "mate" if in_check(board, turn) else "stuck"
		s["winner"] = 1 - turn
	elif count >= REPEATS:
		var verdict: Array = _repeat_verdict(s.checks, first_at, turn)
		s["over"] = verdict[0]
		s["winner"] = verdict[1]
	elif int(s.quiet) >= QUIET_LIMIT:
		s["over"] = "quiet"
	elif log.size() >= MOVE_LIMIT:
		s["over"] = "long"


## Plies from first_at on: a side that gave check with every one of its moves loses if the other did not.
## turn is the side to move at first_at, which is also the side to move now.
static func _repeat_verdict(checks: Array, first_at: int, turn: int) -> Array:
	var all_check: Array = [true, true]
	for i in range(first_at, checks.size()):
		var mover: int = (turn + i - first_at) % 2
		if int(checks[i]) == 0:
			all_check[mover] = false
	if all_check[0] and not all_check[1]:
		return ["perpetual", 1]
	if all_check[1] and not all_check[0]:
		return ["perpetual", 0]
	return ["repeat", -1]


## Replays a log from a head start. {} if any move is refused or a value is not a number.
static func replay(head: Variant, log: Variant) -> Dictionary:
	if typeof(head) != TYPE_INT and typeof(head) != TYPE_FLOAT:
		return {}
	if typeof(log) != TYPE_ARRAY:
		return {}
	var hv: int = int(head)
	if float(hv) != float(head) or hv < 0 or hv > 3:
		return {}
	var st: Dictionary = new_game(hv)
	for x in log:
		var tv: int = typeof(x)
		if tv != TYPE_INT and tv != TYPE_FLOAT:
			return {}
		if float(int(x)) != float(x):
			return {}
		var nxt: Dictionary = play(st, int(x))
		if is_same(nxt, st):
			return {}
		st = nxt
	return st


## Points of the pieces that attack the general of the side to move (the enemy general when facing).
static func checkers(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var board: PackedInt32Array = st.board
	var gp: int = general_point(board, st.turn)
	if gp < 0:
		return out
	for p in attackers(board, gp, 1 - int(st.turn)):
		out.append(p)
	return out


## When the side to move has lost by mate or stuck: each palace point one straight step from its general.
## kind "own" (its own piece) or "covered" (attacked, with "by" = attackers if the general stood there).
static func mate_reasons(st: Dictionary) -> Array:
	var out: Array = []
	var over: String = st.over
	if over != "mate" and over != "stuck":
		return out
	var board: PackedInt32Array = st.board
	var turn: int = st.turn
	var gp: int = general_point(board, turn)
	if gp < 0:
		return out
	for d in 4:
		var q: int = NB[d * POINTS + gp]
		if q < 0 or not _in_palace(turn, q / COLS, q % COLS):
			continue
		var w: int = board[q]
		if w != 0 and side_of(w) == turn:
			out.append({"p": q, "kind": "own", "by": []})
			continue
		var nb := board.duplicate()
		apply_fast(nb, move(gp, q))
		out.append({"p": q, "kind": "covered", "by": Array(attackers(nb, q, 1 - turn))})
	return out


## [pieces of side 0 taken, pieces of side 1 taken], each PackedInt32Array(8) counted by type. Head-start
## pieces are not counted as taken.
static func taken(st: Dictionary) -> Array:
	var head: int = int(st.head)
	var board: PackedInt32Array = st.board
	var start := [0, 1, 2, 2, 2, 2, 2, 5]
	var armies: Array = []
	for s in 2:
		var army := PackedInt32Array()
		army.resize(8)
		for t in range(1, 8):
			army[t] = start[t]
		armies.append(army)
	if head & 1:
		armies[1][HORSE] -= 1
	if head & 2:
		armies[1][ROOK] -= 1
	for p in POINTS:
		var v: int = board[p]
		if v != 0:
			armies[side_of(v)][type_of(v)] -= 1
	return armies


## What is in the way of the piece on `from`, for drawing. Leg and eye blocks list the jumps they cut off
## that would otherwise land on a point (not own). A cannon's screen block lists the enemy it could take.
@warning_ignore("integer_division")
static func blocks(board: PackedInt32Array, from: int) -> Array:
	var out: Array = []
	if not _in_range(from) or board[from] == 0:
		return out
	var v: int = board[from]
	var s: int = side_of(v)
	var t: int = type_of(v)
	var fr: int = from / COLS
	var fc: int = from % COLS
	if t == HORSE:
		for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
			var lr: int = fr + d[0]
			var lc: int = fc + d[1]
			if not _in_grid(lr, lc) or board[lr * COLS + lc] == 0:
				continue
			var to: Array = []
			for tgt in _horse_behind_leg(fr, fc, d):
				var tr: int = tgt[0]
				var tc: int = tgt[1]
				if _in_grid(tr, tc) and (board[tr * COLS + tc] == 0 or side_of(board[tr * COLS + tc]) != s):
					to.append(tr * COLS + tc)
			if not to.is_empty():
				out.append({"kind": "leg", "at": lr * COLS + lc, "to": to})
	elif t == ELEPHANT:
		for d in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
			var er: int = fr + d[0]
			var ec: int = fc + d[1]
			var tr: int = fr + 2 * d[0]
			var tc: int = fc + 2 * d[1]
			if not _in_grid(er, ec) or board[er * COLS + ec] == 0:
				continue
			if not _in_grid(tr, tc) or not _own_side(s, tr):
				continue
			var tgt: int = tr * COLS + tc
			if board[tgt] == 0 or side_of(board[tgt]) != s:
				out.append({"kind": "eye", "at": er * COLS + ec, "to": [tgt]})
	elif t == CANNON:
		for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
			var r: int = fr + d[0]
			var c: int = fc + d[1]
			while _in_grid(r, c) and board[r * COLS + c] == 0:
				r += d[0]
				c += d[1]
			if not _in_grid(r, c):
				continue
			var screen: int = r * COLS + c
			r += d[0]
			c += d[1]
			while _in_grid(r, c) and board[r * COLS + c] == 0:
				r += d[0]
				c += d[1]
			if not _in_grid(r, c):
				continue
			var target: int = r * COLS + c
			if side_of(board[target]) != s:
				out.append({"kind": "screen", "at": screen, "to": [target]})
	return out


## The two jumps a horse makes past the leg in direction d from (fr, fc), as [row, col] pairs.
static func _horse_behind_leg(fr: int, fc: int, d: Array) -> Array:
	if d[0] != 0:
		return [[fr + 2 * d[0], fc + 1], [fr + 2 * d[0], fc - 1]]
	return [[fr + 1, fc + 2 * d[1]], [fr - 1, fc + 2 * d[1]]]


static func _in_grid(r: int, c: int) -> bool:
	return r >= 0 and r < ROWS and c >= 0 and c < COLS


static func _on_board(p: int) -> bool:
	if not _in_range(p):
		return false
	var r: int = p / COLS
	var c: int = p % COLS
	return r >= 0 and r < ROWS and c >= 0 and c < COLS
