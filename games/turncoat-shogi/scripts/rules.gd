extends RefCounted
## Pure rules for Turncoat Shogi (9x9 and 5x5). Static only. Spec: DESIGN.md "Rules as built" and "Code contract".
## Square p = row * n + col, row 0 at the top. Piece v = type | side << 4; turned over = type + 8; PAWN 1 .. KING 8.
## Move m = to | from << 7 | turn << 14; a drop has from = 81 + type. Side 0 moves up.

const PAWN := 1
const LANCE := 2
const KNIGHT := 3
const SILVER := 4
const GOLD := 5
const BISHOP := 6
const ROOK := 7
const KING := 8
const TURN_BIT := 1 << 14
const DROP_BASE := 81
const MOVE_LIMIT := 500
const START9 := "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1"
const START5 := "rbsgk/4p/5/P4/KGSBR b - 1"
const LETTERS := "PLNSGBRK"
const DC := [-1, 0, 1, -1, 1, -1, 0, 1]
const DR := [-1, -1, -1, 0, 0, 1, 1, 1]
const GOLD_STEPS := [[0, -1, false], [-1, -1, false], [1, -1, false], [-1, 0, false], [1, 0, false], [0, 1, false]]
const SILVER_STEPS := [[0, -1, false], [-1, -1, false], [1, -1, false], [-1, 1, false], [1, 1, false]]
const KING_STEPS := [[-1, -1, false], [0, -1, false], [1, -1, false], [-1, 0, false], [1, 0, false], [-1, 1, false], [0, 1, false], [1, 1, false]]
const DIAG_SLIDES := [[-1, -1, true], [1, -1, true], [-1, 1, true], [1, 1, true]]
const ORTHO_SLIDES := [[0, -1, true], [0, 1, true], [-1, 0, true], [1, 0, true]]
const ORTHO_STEPS := [[0, -1, false], [0, 1, false], [-1, 0, false], [1, 0, false]]
const DIAG_STEPS := [[-1, -1, false], [1, -1, false], [-1, 1, false], [1, 1, false]]
## Attack masks by side * 16 + type; neighbour tables by d * n * n + p (-1 off the board).
static var STEP_MASK: PackedInt32Array = _mask_table(false)
static var SLIDE_MASK: PackedInt32Array = _mask_table(true)
static var NB5: PackedInt32Array = _build_nb(5)
static var NB9: PackedInt32Array = _build_nb(9)

static func steps(t: int) -> Array:
	if t == PAWN: return [[0, -1, false]]
	if t == LANCE: return [[0, -1, true]]
	if t == KNIGHT: return [[-1, -2, false], [1, -2, false]]
	if t == SILVER: return SILVER_STEPS
	if t == GOLD or (t >= 9 and t <= 12): return GOLD_STEPS
	if t == BISHOP: return DIAG_SLIDES
	if t == ROOK: return ORTHO_SLIDES
	if t == KING: return KING_STEPS
	if t == 14: return DIAG_SLIDES + ORTHO_STEPS
	if t == 15: return ORTHO_SLIDES + DIAG_STEPS
	return []

static func unturned(t: int) -> int: return t - 8 if t >= 9 else t

static func _mask_table(slides: bool) -> PackedInt32Array:
	var table := PackedInt32Array()
	table.resize(32)
	for side in 2:
		for t in range(1, 16):
			for e in steps(t):
				var dr: int = e[1] if side == 0 else -e[1]
				for d in 8:
					if absi(e[1]) <= 1 and bool(e[2]) == slides and DC[d] == e[0] and DR[d] == dr:
						table[side * 16 + t] |= 1 << d
	return table

@warning_ignore("integer_division")
static func _build_nb(n: int) -> PackedInt32Array:
	var nn := n * n
	var table := PackedInt32Array()
	table.resize(8 * nn)
	for d in 8:
		for p in nn:
			var r: int = p / n + int(DR[d])
			var c: int = p % n + int(DC[d])
			table[d * nn + p] = r * n + c if (r >= 0 and r < n and c >= 0 and c < n) else -1
	return table

static func _nb(n: int) -> PackedInt32Array: return NB5 if n == 5 else NB9

@warning_ignore("integer_division")
static func _fwd(n: int, side: int, p: int) -> int: return p / n if side == 0 else n - 1 - p / n
static func _zone(n: int, side: int, p: int) -> bool: return _fwd(n, side, p) < (3 if n == 9 else 1)

## A pawn or lance on its last row, or a knight on its last two, could never move again.
static func _dead(n: int, side: int, t: int, q: int) -> bool:
	var f := _fwd(n, side, q)
	return ((t == PAWN or t == LANCE) and f == 0) or (t == KNIGHT and f < 2)

static func _pawn_on_file(board: PackedInt32Array, n: int, side: int, col: int) -> bool:
	for r in n:
		if board[r * n + col] == PAWN | (side << 4):
			return true
	return false

static func pseudo_moves(board: PackedInt32Array, hands: Array, n: int, turn: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in n * n:
		var v: int = board[p]
		if v != 0 and (v >> 4) == turn:
			_piece_moves(board, n, turn, p, v & 15, out)
	_drop_moves(board, hands[turn], n, turn, out)
	return out

@warning_ignore("integer_division")
static func _piece_moves(board: PackedInt32Array, n: int, side: int, p: int, t: int, out: PackedInt32Array) -> void:
	if t == KNIGHT:
		var nr := p / n + (-2 if side == 0 else 2)
		for dc in [-1, 1]:
			var c2: int = p % n + dc
			if nr >= 0 and nr < n and c2 >= 0 and c2 < n and (board[nr * n + c2] == 0 or (board[nr * n + c2] >> 4) != side):
				_emit(n, side, p, KNIGHT, nr * n + c2, out)
		return
	var nn := n * n
	var nb := _nb(n)
	for d in 8:
		var slide := (SLIDE_MASK[side * 16 + t] >> d) & 1
		if slide == 0 and ((STEP_MASK[side * 16 + t] >> d) & 1) == 0:
			continue
		var q: int = nb[d * nn + p]
		while q >= 0:
			var w: int = board[q]
			if w != 0 and (w >> 4) == side:
				break
			_emit(n, side, p, t, q, out)
			if w != 0 or slide == 0:
				break
			q = nb[d * nn + q]

## Appends p -> q with its turn choices: a dead landing forces the turned form.
static func _emit(n: int, side: int, p: int, t: int, q: int, out: PackedInt32Array) -> void:
	var m := q | (p << 7)
	if t >= 9 or t == GOLD or t == KING:
		out.append(m)
	elif _dead(n, side, t, q):
		out.append(m | TURN_BIT)
	else:
		out.append(m)
		if _zone(n, side, p) or _zone(n, side, q):
			out.append(m | TURN_BIT)

static func _drop_moves(board: PackedInt32Array, hand: PackedInt32Array, n: int, side: int, out: PackedInt32Array) -> void:
	for t in range(PAWN, ROOK + 1):
		if hand[t] == 0:
			continue
		for q in n * n:
			if board[q] == 0 and not _dead(n, side, t, q) and not (t == PAWN and _pawn_on_file(board, n, side, q % n)):
				out.append(q | ((DROP_BASE + t) << 7))

static func _attacks(w: int, by: int, table: PackedInt32Array, od: int) -> bool:
	return w != 0 and (w >> 4) == by and ((table[by * 16 + (w & 15)] >> od) & 1) == 1

@warning_ignore("integer_division")
static func _scan(board: PackedInt32Array, n: int, p: int, by: int, out: Array, stop_first: bool) -> bool:
	var nn := n * n
	var nb := _nb(n)
	for d in 8:
		var q: int = nb[d * nn + p]
		if q < 0:
			continue
		var hit := _attacks(board[q], by, STEP_MASK, 7 - d)
		while q >= 0 and board[q] == 0:
			q = nb[d * nn + q]
		hit = hit or (q >= 0 and _attacks(board[q], by, SLIDE_MASK, 7 - d))
		if hit:
			if stop_first:
				return true
			out.append(q)
	var nr := p / n + (2 if by == 0 else -2)
	var c := p % n
	for dc in [-1, 1]:
		var c2: int = c + dc
		if nr >= 0 and nr < n and c2 >= 0 and c2 < n and board[nr * n + c2] == KNIGHT | (by << 4):
			if stop_first:
				return true
			out.append(nr * n + c2)
	return not out.is_empty()

static func attacked(board: PackedInt32Array, n: int, p: int, by: int) -> bool:
	return p >= 0 and _scan(board, n, p, by, [], true)

static func king_square(board: PackedInt32Array, side: int) -> int:
	for p in board.size():
		if board[p] == KING | (side << 4):
			return p
	return -1

static func in_check(board: PackedInt32Array, n: int, side: int) -> bool:
	var k := king_square(board, side)
	return k >= 0 and attacked(board, n, k, 1 - side)

static func apply_fast(board: PackedInt32Array, hands: Array, m: int, turn: int) -> int:
	var to := m & 127
	var fr := (m >> 7) & 127
	if fr >= DROP_BASE:
		board[to] = (fr - DROP_BASE) | (turn << 4)
		_hand_add(hands, turn, fr - DROP_BASE, -1)
		return 0
	var cap: int = board[to]
	if cap != 0:
		_hand_add(hands, turn, cap, 1)
	var nv: int = board[fr]
	if (m & TURN_BIT) != 0:
		nv = (unturned(nv & 15) + 8) | (turn << 4)
	board[to] = nv
	board[fr] = 0
	return cap

static func undo_fast(board: PackedInt32Array, hands: Array, m: int, turn: int, captured: int) -> void:
	var to := m & 127
	var fr := (m >> 7) & 127
	if fr >= DROP_BASE:
		board[to] = 0
		_hand_add(hands, turn, fr - DROP_BASE, 1)
		return
	var nv: int = board[to]
	if (m & TURN_BIT) != 0:
		nv = unturned(nv & 15) | (turn << 4)
	board[fr] = nv
	board[to] = captured
	if captured != 0:
		_hand_add(hands, turn, captured, -1)

static func _hand_add(hands: Array, side: int, v: int, delta: int) -> void:
	var t := unturned(v & 15)
	if t != KING:
		hands[side][t] = hands[side][t] + delta

static func _refusal(board: PackedInt32Array, hands: Array, n: int, side: int, m: int, ks: int) -> String:
	var cap := apply_fast(board, hands, m, side)
	var k := to_of(m) if from_of(m) == ks else ks
	var ko := king_square(board, 1 - side)
	var res := ""
	if k >= 0 and attacked(board, n, k, 1 - side):
		res = "open"
	elif type_of_drop(m) == PAWN and ko >= 0 and attacked(board, n, ko, side) and not _has_legal(board, hands, n, 1 - side):
		res = "pawn_mate"
	undo_fast(board, hands, m, side, cap)
	return res

static func _has_legal(board: PackedInt32Array, hands: Array, n: int, side: int) -> bool:
	var ks := king_square(board, side)
	for m in pseudo_moves(board, hands, n, side):
		if _refusal(board, hands, n, side, m, ks) == "":
			return true
	return false

## Legal moves of side (only the piece on from when from >= 0). Board and hands are restored.
static func legal_packed(board: PackedInt32Array, hands: Array, n: int, side: int, from: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ks := king_square(board, side)
	var pm := pseudo_moves(board, hands, n, side)
	if from >= 0:
		pm = PackedInt32Array()
		if board[from] != 0 and (board[from] >> 4) == side:
			_piece_moves(board, n, side, from, board[from] & 15, pm)
	for m in pm:
		if _refusal(board, hands, n, side, m, ks) == "":
			out.append(m)
	return out

static func _drop_reason(board: PackedInt32Array, hands: Array, n: int, side: int, t: int, to: int) -> String:
	if t < PAWN or t > ROOK or hands[side][t] == 0:
		return "own"
	if to < 0 or to >= n * n or board[to] != 0:
		return "reach"
	if t == PAWN and _pawn_on_file(board, n, side, to % n):
		return "file"
	if _dead(n, side, t, to):
		return "stuck"
	return _refusal(board, hands, n, side, drop(t, to), king_square(board, side))

static func _copy_hands(hands: Array) -> Array:
	return [hands[0].duplicate(), hands[1].duplicate()]

static func move(from: int, to: int, turn_over: bool = false) -> int: return to | (from << 7) | (TURN_BIT if turn_over else 0)
static func drop(t: int, to: int) -> int: return to | ((DROP_BASE + t) << 7)
static func to_of(m: int) -> int: return m & 127
static func from_of(m: int) -> int: return (m >> 7) & 127
static func type_of_drop(m: int) -> int: return from_of(m) - DROP_BASE if from_of(m) >= DROP_BASE else 0
static func turns(m: int) -> bool: return (m & TURN_BIT) != 0

static func _key(board: PackedInt32Array, hands: Array, turn: int) -> int:
	return hash([board, hands[0], hands[1], turn])

## [over, winner] for a side to move: no legal move is a loss, "mate" when in check, else "stuck".
static func _no_move_end(board: PackedInt32Array, hands: Array, n: int, side: int) -> Array:
	if _has_legal(board, hands, n, side):
		return ["", -1]
	return ["mate" if in_check(board, n, side) else "stuck", 1 - side]

static func _build(n: int, head: int, board: PackedInt32Array, hands: Array, turn: int) -> Dictionary:
	var end := _no_move_end(board, hands, n, turn)
	return {"n": n, "head": head, "board": board, "hands": hands, "turn": turn, "log": [], "checks": [], "keys": {_key(board, hands, turn): [1, 0]}, "over": end[0], "winner": end[1]}

static func _parse(n: int, text: String) -> Array:
	var parts := text.strip_edges().split(" ", false)
	var rows := parts[0].split("/") if parts.size() >= 2 else PackedStringArray()
	if (n != 5 and n != 9) or parts.size() < 2 or rows.size() != n or not (parts[1] in ["b", "w"]):
		return []
	var board := PackedInt32Array()
	board.resize(n * n)
	for r in n:
		if not _parse_row(rows[r], n, r, board):
			return []
	var hands := [PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])]
	if parts.size() > 2 and parts[2] != "-" and not _parse_hand(parts[2], hands):
		return []
	return [board, int(parts[1] == "w"), hands[0], hands[1]]

static func _parse_row(s: String, n: int, r: int, board: PackedInt32Array) -> bool:
	var col := 0
	var promo := false
	for i in s.length():
		var ch := s[i]
		if ch == "+":
			promo = true
		elif ch.is_valid_int():
			col += int(ch)
		else:
			var t := LETTERS.find(ch.to_upper()) + 1
			if t == 0 or col >= n or (promo and t in [GOLD, KING]):
				return false
			board[r * n + col] = (t + (8 if promo else 0)) | (int(ch != ch.to_upper()) << 4)
			col += 1
			promo = false
	return col == n and not promo

static func _parse_hand(s: String, hands: Array) -> bool:
	var count := 0
	for i in s.length():
		var ch := s[i]
		var t := LETTERS.find(ch.to_upper()) + 1
		if ch.is_valid_int():
			count = count * 10 + int(ch)
		elif t == 0 or t == KING:
			return false
		else:
			hands[int(ch != ch.to_upper())][t] += maxi(count, 1)
			count = 0
	return count == 0

static func new_game(n: int = 9, head: int = 0) -> Dictionary:
	if (n != 5 and n != 9) or head < 0 or head > 3:
		return {}
	var parsed := _parse(n, START9 if n == 9 else START5)
	var board: PackedInt32Array = parsed[0]
	for bit in 2:
		var p := board.find((BISHOP if bit == 0 else ROOK) | 16)
		if ((head >> bit) & 1) == 1 and p >= 0:
			board[p] = 0
	return _build(n, head, board, [parsed[2], parsed[3]], 1 if head > 0 else parsed[1])

static func from_sfen(n: int, text: String) -> Dictionary:
	var parsed := _parse(n, text)
	return {} if parsed.is_empty() else _build(n, 0, parsed[0], [parsed[2], parsed[3]], parsed[1])

static func from_position(n: int, board: Array, hand0: Array, hand1: Array, turn: int) -> Dictionary:
	return _build(n, 0, PackedInt32Array(board), [PackedInt32Array(hand0), PackedInt32Array(hand1)], turn)

static func legal_moves(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if st.over == "":
		for m in legal_packed(st.board.duplicate(), _copy_hands(st.hands), st.n, st.turn):
			out.append(m)
	return out

static func targets(st: Dictionary, from: int) -> Array[int]:
	var out: Array[int] = []
	if st.over != "":
		return out
	var board: PackedInt32Array = st.board.duplicate()
	var hands := _copy_hands(st.hands)
	if from < DROP_BASE:
		for m in legal_packed(board, hands, st.n, st.turn, from):
			if not out.has(to_of(m)):
				out.append(to_of(m))
	else:
		for q in st.n * st.n:
			if _drop_reason(board, hands, st.n, st.turn, from - DROP_BASE, q) == "":
				out.append(q)
	return out

## "" when a legal move exists, else "over", "reach", "own", "open", "file", "stuck" or "pawn_mate".
static func why_not(st: Dictionary, from: int, to: int) -> String:
	if st.over != "":
		return "over"
	var n: int = st.n
	var side: int = st.turn
	var board: PackedInt32Array = st.board.duplicate()
	var hands := _copy_hands(st.hands)
	if from >= DROP_BASE:
		return _drop_reason(board, hands, n, side, from - DROP_BASE, to)
	var nn := n * n
	if from < 0 or from >= nn or board[from] == 0 or (board[from] >> 4) != side:
		return "own"
	if to < 0 or to >= nn:
		return "reach"
	if board[to] != 0 and (board[to] >> 4) == side:
		return "own"
	for m in legal_packed(board, hands, n, side, from):
		if to_of(m) == to:
			return ""
	var pm := PackedInt32Array()
	_piece_moves(board, n, side, from, board[from] & 15, pm)
	for m in pm:
		if to_of(m) == to:
			return "open"
	return "reach"

## "no" when only one form is possible, "may" when turning over is optional, "must" when forced.
static func turn_choice(st: Dictionary, from: int, to: int) -> String:
	if st.over != "" or from >= DROP_BASE:
		return "no"
	var plain := false
	var turned := false
	for m in legal_packed(st.board.duplicate(), _copy_hands(st.hands), st.n, st.turn, from):
		if to_of(m) == to:
			turned = turned or turns(m)
			plain = plain or not turns(m)
	return "may" if plain and turned else ("must" if turned else "no")

static func play(st: Dictionary, m: int) -> Dictionary:
	if st.over != "":
		return st
	var n: int = st.n
	var side: int = st.turn
	var board: PackedInt32Array = st.board.duplicate()
	var hands := _copy_hands(st.hands)
	if not pseudo_moves(board, hands, n, side).has(m) or _refusal(board, hands, n, side, m, king_square(board, side)) != "":
		return st
	apply_fast(board, hands, m, side)
	var nt := 1 - side
	var history: Array = st.log + [m]
	var checks: Array = st.checks + [1 if in_check(board, n, nt) else 0]
	var keys: Dictionary = st.keys.duplicate()
	var key := _key(board, hands, nt)
	var rec: Array = keys.get(key, [0, history.size()])
	keys[key] = [rec[0] + 1, rec[1]]
	var end := _no_move_end(board, hands, n, nt)
	var over: String = end[0]
	var winner: int = end[1]
	if over == "" and rec[0] + 1 >= 4:
		var verdict := _repeat_end(checks, rec[1], nt)
		over = verdict[0]
		winner = verdict[1]
	elif over == "" and history.size() >= MOVE_LIMIT:
		over = "long"
	return {"n": n, "head": st.head, "board": board, "hands": hands, "turn": nt, "log": history, "checks": checks, "keys": keys, "over": over, "winner": winner}

static func _repeat_end(checks: Array, first: int, side0: int) -> Array:
	var a := true
	var b := true
	for i in range(first, checks.size()):
		if (i - first) % 2 == 0:
			a = a and checks[i] == 1
		else:
			b = b and checks[i] == 1
	return ["repeat", -1] if a == b else ["perpetual", (1 - side0) if a else side0]

static func replay(n: int, head: int, log_value: Variant) -> Dictionary:
	if typeof(log_value) != TYPE_ARRAY or (n != 5 and n != 9) or head < 0 or head > 3:
		return {}
	var st := new_game(n, head)
	for x in log_value:
		var m := -1
		if typeof(x) == TYPE_INT and x >= 0 and x < 1 << 21:
			m = x
		elif typeof(x) == TYPE_FLOAT and x == floor(x) and x >= 0.0 and x < 1.0e6:
			m = int(x)
		var nxt := play(st, m) if m >= 0 else st
		if is_same(nxt, st):
			return {}
		st = nxt
	return st

static func checkers(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var ks := king_square(st.board, st.turn)
	if ks >= 0:
		_scan(st.board, st.n, ks, 1 - st.turn, out, false)
	return out

## One entry per neighbour of a mated king: "own", "covered" (by = attackers, king removed), "free" or "off" (p = -1).
static func mate_reasons(st: Dictionary) -> Array:
	var out: Array = []
	var n: int = st.n
	var side: int = st.turn
	var board: PackedInt32Array = st.board.duplicate()
	var ks := king_square(board, side)
	var nb := _nb(n)
	for d in (8 if ks >= 0 else 0):
		var q: int = nb[d * n * n + ks]
		var by: Array = []
		if q < 0:
			out.append({"p": -1, "kind": "off", "by": by})
		elif board[q] != 0 and (board[q] >> 4) == side:
			out.append({"p": q, "kind": "own", "by": by})
		else:
			var without := board.duplicate()
			without[ks] = 0
			_scan(without, n, q, 1 - side, by, false)
			out.append({"p": q, "kind": "covered" if not by.is_empty() else "free", "by": by})
	return out
