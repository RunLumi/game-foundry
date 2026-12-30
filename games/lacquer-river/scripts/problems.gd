extends RefCounted
## Crossings: 60 small Xiangqi checkmate problems (DESIGN.md "Crossings: 60 small endings").
## You move first and every move of yours must give check; the defender may answer with any
## legal move. The LIST block is written by tools/make_problems.py and proven by
## tools/crossings.c and tools/verify_problems.py. The solver is pure (no UI, no autoload)
## and works on rules.gd states only.

const R = preload("res://scripts/rules.gd")
const PER_CHAPTER := 10
const GENERAL := 1
const MEMO_LIMIT := 200000
const UNREACHED := 999

# BEGIN GENERATED PROBLEMS (tools/make_problems.py)
const LIST := [
	{"chapter": 0, "at": [3, 17, 9, 5, 53, 5, 86, 1], "n": 1},  # 00 First crossings: rook 8,5 to 8,0
	{"chapter": 0, "at": [12, 17, 31, 5, 76, 1], "n": 1},  # 01 First crossings: rook 4,3 to 3,3
	{"chapter": 0, "at": [2, 19, 3, 17, 26, 5, 76, 1], "n": 1},  # 02 First crossings: rook 8,2 to 3,2
	{"chapter": 0, "at": [2, 19, 12, 17, 35, 5, 85, 1], "n": 1},  # 03 First crossings: rook 8,3 to 3,3
	{"chapter": 0, "at": [3, 17, 6, 19, 24, 5, 67, 1], "n": 1},  # 04 First crossings: rook 6,2 to 3,2
	{"chapter": 0, "at": [3, 21, 4, 17, 21, 5, 68, 1], "n": 1},  # 05 First crossings: rook 3,2 to 4,2
	{"chapter": 0, "at": [3, 21, 4, 17, 30, 5, 77, 1], "n": 1},  # 06 First crossings: rook 3,3 to 4,3
	{"chapter": 0, "at": [4, 17, 5, 21, 54, 5, 84, 1], "n": 1},  # 07 First crossings: rook 0,6 to 4,6
	{"chapter": 0, "at": [5, 17, 6, 19, 19, 5, 67, 1], "n": 1},  # 08 First crossings: rook 1,2 to 5,2
	{"chapter": 0, "at": [5, 17, 6, 19, 28, 5, 85, 1], "n": 1},  # 09 First crossings: rook 1,3 to 5,3
	{"chapter": 1, "at": [2, 19, 3, 17, 21, 4, 31, 6, 68, 1], "n": 1},  # 10 Over the screen: cannon 4,3 to 3,3
	{"chapter": 1, "at": [2, 19, 3, 17, 21, 4, 36, 6, 86, 1], "n": 1},  # 11 Over the screen: cannon 0,4 to 3,4
	{"chapter": 1, "at": [2, 19, 3, 17, 21, 4, 49, 6, 77, 1], "n": 1},  # 12 Over the screen: cannon 4,5 to 3,5
	{"chapter": 1, "at": [2, 19, 5, 17, 23, 4, 27, 6, 85, 1], "n": 1},  # 13 Over the screen: cannon 0,3 to 5,3
	{"chapter": 1, "at": [3, 17, 6, 19, 21, 4, 33, 6, 77, 1], "n": 1},  # 14 Over the screen: cannon 6,3 to 3,3
	{"chapter": 1, "at": [3, 18, 4, 17, 13, 18, 18, 6, 68, 1], "n": 1},  # 15 Over the screen: cannon 0,2 to 0,0
	{"chapter": 1, "at": [3, 18, 4, 17, 13, 18, 20, 6, 75, 1], "n": 1},  # 16 Over the screen: cannon 2,2 to 2,0
	{"chapter": 1, "at": [4, 17, 5, 18, 13, 18, 25, 6, 75, 1], "n": 1},  # 17 Over the screen: cannon 7,2 to 7,0
	{"chapter": 1, "at": [4, 17, 5, 18, 13, 18, 34, 6, 68, 1], "n": 1},  # 18 Over the screen: cannon 7,3 to 7,0
	{"chapter": 1, "at": [6, 19, 12, 17, 14, 4, 43, 6, 76, 1], "n": 1},  # 19 Over the screen: cannon 7,4 to 7,1
	{"chapter": 2, "at": [2, 19, 3, 17, 9, 4, 13, 7, 77, 1], "n": 1},  # 20 The horse's leg: horse 0,1 to 2,2
	{"chapter": 2, "at": [2, 19, 3, 17, 12, 4, 30, 5, 86, 1], "n": 1},  # 21 The horse's leg: horse 3,1 to 5,2
	{"chapter": 2, "at": [2, 19, 3, 17, 13, 5, 31, 4, 77, 1], "n": 1},  # 22 The horse's leg: horse 4,3 to 2,2
	{"chapter": 2, "at": [2, 19, 4, 17, 12, 7, 26, 4, 77, 1], "n": 1},  # 23 The horse's leg: horse 8,2 to 6,1
	{"chapter": 2, "at": [2, 19, 5, 17, 13, 7, 43, 4, 76, 1], "n": 1},  # 24 The horse's leg: horse 7,4 to 6,2
	{"chapter": 2, "at": [3, 18, 4, 17, 13, 18, 30, 4, 86, 1], "n": 1},  # 25 The horse's leg: horse 3,3 to 2,1
	{"chapter": 2, "at": [4, 17, 6, 19, 24, 4, 28, 4, 84, 1], "n": 1},  # 26 The horse's leg: horse 1,3 to 2,1
	{"chapter": 2, "at": [10, 4, 13, 18, 21, 18, 22, 17, 86, 1], "n": 1},  # 27 The horse's leg: horse 1,1 to 2,3
	{"chapter": 2, "at": [2, 19, 4, 17, 5, 18, 15, 5, 22, 4, 84, 1], "n": 1},  # 28 The horse's leg: horse 4,2 to 2,1
	{"chapter": 2, "at": [3, 18, 5, 17, 6, 19, 21, 4, 33, 4, 76, 1], "n": 1},  # 29 The horse's leg: horse 6,3 to 7,1
	{"chapter": 3, "at": [14, 17, 34, 5, 67, 1], "n": 1},  # 30 Face to face: rook 7,3 to 5,3
	{"chapter": 3, "at": [21, 17, 29, 5, 76, 1], "n": 1},  # 31 Face to face: rook 2,3 to 3,3
	{"chapter": 3, "at": [21, 17, 42, 5, 85, 1], "n": 1},  # 32 Face to face: rook 6,4 to 3,4
	{"chapter": 3, "at": [3, 17, 5, 18, 20, 5, 67, 1], "n": 1},  # 33 Face to face: rook 2,2 to 3,2
	{"chapter": 3, "at": [3, 17, 18, 19, 25, 5, 76, 1], "n": 1},  # 34 Face to face: rook 7,2 to 3,2
	{"chapter": 3, "at": [3, 17, 18, 19, 35, 5, 67, 1], "n": 1},  # 35 Face to face: rook 8,3 to 3,3
	{"chapter": 3, "at": [5, 17, 18, 5, 26, 19, 85, 1], "n": 1},  # 36 Face to face: rook 0,2 to 5,2
	{"chapter": 3, "at": [22, 17, 23, 18, 45, 5, 75, 1], "n": 1},  # 37 Face to face: rook 0,5 to 4,5
	{"chapter": 3, "at": [2, 19, 4, 17, 16, 5, 41, 5, 77, 1], "n": 1},  # 38 Face to face: rook 5,4 to 5,0
	{"chapter": 3, "at": [2, 19, 4, 17, 22, 7, 59, 5, 77, 1], "n": 1},  # 39 Face to face: rook 5,6 to 5,0
	{"chapter": 4, "at": [2, 19, 3, 17, 13, 4, 61, 5, 68, 1], "n": 2},  # 40 Two moves: horse 4,1 to 2,2
	{"chapter": 4, "at": [2, 19, 3, 17, 14, 5, 39, 4, 68, 1], "n": 2},  # 41 Two moves: horse 3,4 to 2,2
	{"chapter": 4, "at": [2, 19, 3, 17, 27, 4, 49, 5, 68, 1], "n": 2},  # 42 Two moves: horse 0,3 to 2,2
	{"chapter": 4, "at": [2, 19, 3, 22, 4, 17, 44, 5, 68, 1], "n": 2},  # 43 Two moves: rook 8,4 to 4,4
	{"chapter": 4, "at": [2, 19, 4, 17, 14, 7, 37, 5, 84, 1], "n": 2},  # 44 Two moves: rook 1,4 to 4,4
	{"chapter": 4, "at": [3, 17, 6, 19, 14, 20, 69, 5, 76, 1], "n": 2},  # 45 Two moves: rook 6,7 to 3,7
	{"chapter": 4, "at": [2, 19, 3, 17, 11, 7, 13, 18, 77, 1, 80, 5], "n": 2},  # 46 Two moves: rook 8,8 to 8,0
	{"chapter": 4, "at": [2, 19, 3, 18, 13, 17, 29, 5, 42, 5, 86, 1], "n": 2},  # 47 Two moves: rook 2,3 to 2,1
	{"chapter": 4, "at": [2, 19, 4, 17, 14, 7, 22, 19, 29, 5, 77, 1], "n": 2},  # 48 Two moves: soldier 5,1 to 5,0
	{"chapter": 4, "at": [2, 19, 4, 17, 21, 5, 22, 19, 29, 5, 66, 1], "n": 2},  # 49 Two moves: rook 3,2 to 3,0
	{"chapter": 5, "at": [3, 17, 19, 5, 22, 19, 67, 1], "n": 3},  # 50 Three moves: rook 1,2 to 3,2
	{"chapter": 5, "at": [5, 17, 22, 19, 24, 5, 85, 1], "n": 3},  # 51 Three moves: rook 6,2 to 5,2
	{"chapter": 5, "at": [5, 17, 22, 19, 26, 5, 76, 1], "n": 3},  # 52 Three moves: rook 8,2 to 5,2
	{"chapter": 5, "at": [2, 19, 3, 17, 11, 5, 27, 5, 86, 1], "n": 3},  # 53 Three moves: rook 2,1 to 2,0
	{"chapter": 5, "at": [2, 19, 4, 17, 19, 5, 68, 1, 70, 5], "n": 3},  # 54 Three moves: rook 7,7 to 7,0
	{"chapter": 5, "at": [2, 19, 9, 4, 22, 17, 29, 5, 68, 1], "n": 3},  # 55 Three moves: rook 2,3 to 4,3
	{"chapter": 5, "at": [2, 19, 3, 17, 18, 5, 22, 19, 43, 5, 67, 1], "n": 3},  # 56 Three moves: rook 7,4 to 7,0
	{"chapter": 5, "at": [3, 18, 4, 17, 20, 5, 23, 5, 38, 19, 86, 1], "n": 3},  # 57 Three moves: rook 5,2 to 5,0
	{"chapter": 5, "at": [3, 18, 4, 17, 26, 19, 32, 5, 33, 5, 77, 1], "n": 3},  # 58 Three moves: rook 5,3 to 5,0
	{"chapter": 5, "at": [4, 17, 10, 4, 13, 18, 22, 19, 28, 4, 86, 1], "n": 3},  # 59 Three moves: horse 1,3 to 2,1
]
# END GENERATED PROBLEMS

static var _memo: Dictionary = {}


static func count() -> int:
	return LIST.size()


static func chapter_of(i: int) -> int:
	return int(LIST[i]["chapter"])


## Moves of ours allowed in crossing i.
static func moves_of(i: int) -> int:
	return int(LIST[i]["n"])


static func start(i: int) -> Dictionary:
	var board: Array = []
	board.resize(90)
	board.fill(0)
	var at: Array = LIST[i]["at"]
	for k in range(0, at.size(), 2):
		board[int(at[k])] = int(at[k + 1])
	return R.from_position(board, 0)


## Our moves made so far, at either turn (log holds our move, their reply, ...).
static func _used(st: Dictionary) -> int:
	return (int(st.log.size()) + 1) / 2


## Legal replay of a saved log; {} if anything is garbage, not legal, or not a check of ours.
static func replay(i: int, log: Variant) -> Dictionary:
	if typeof(log) != TYPE_ARRAY or (log as Array).size() > 2 * moves_of(i) - 1:
		return {}
	var st := start(i)
	for raw in log:
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			return {}
		var m := int(raw)
		if float(m) != float(raw) or m < 0 or m >= 90 * 128 or st.over != "":
			return {}
		if int(st.turn) == 0:
			if not _checks(st).has(m):
				return {}
		elif not R.legal_moves(st).has(m):
			return {}
		var nxt: Dictionary = R.play(st, m)
		if is_same(nxt, st):
			return {}
		st = nxt
	return st


## "play", "solved" (their general has no legal move), or "failed" (out of moves, or no forced
## mate is left after their reply).
static func status(i: int, st: Dictionary) -> String:
	if int(st.turn) == 1:
		return "solved" if R.legal_moves(st).is_empty() else "play"
	if (st.log as Array).is_empty():
		return "play"
	var left := moves_of(i) - _used(st)
	if left <= 0:
		return "failed"
	return "play" if _mate(st, left) else "failed"


## True when move m is a check of ours that forces mate within the moves left.
static func works(i: int, st: Dictionary, m: int) -> bool:
	if int(st.turn) != 0:
		return false
	var left := moves_of(i) - _used(st)
	if left <= 0:
		return false
	var nxt: Dictionary = R.play(st, m)
	if is_same(nxt, st) or not R.in_check(nxt.board, int(nxt.turn)):
		return false
	return _after(nxt, left)


## Their reply at their turn: the one that gets away, or else the longest defence.
static func answer(i: int, st: Dictionary) -> int:
	var replies: Array = R.legal_moves(st)
	if replies.is_empty():
		return -1
	var left := moves_of(i) - _used(st)  # our moves still to come after their reply
	var best := -1
	var best_delay := -1
	for r in replies:
		var nxt: Dictionary = R.play(st, int(r))
		var delay := UNREACHED
		for j in range(1, left + 1):
			if _mate(nxt, j):
				delay = j
				break
		if delay > best_delay:
			best_delay = delay
			best = int(r)
	return best


## The move that works, or -1 when none does.
static func hint(i: int, st: Dictionary) -> int:
	if int(st.turn) != 0:
		return -1
	for m in R.legal_moves(st):
		if works(i, st, int(m)):
			return int(m)
	return -1


## Why their reply defeats our check: "take" (captures the checking piece), "step" (the general
## moves away) or "block" (a piece is put in the way).
static func why_failed(i: int, st: Dictionary, reply: int) -> String:
	var to := reply & 127
	var frm := reply >> 7
	if R.checkers(st).has(to):
		return "take"
	if (int(st.board[frm]) & 15) == GENERAL:
		return "step"
	return "block"


## Our legal moves that give check, at our turn.
static func _checks(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for m in R.legal_moves(st):
		var nxt: Dictionary = R.play(st, int(m))
		if not is_same(nxt, st) and R.in_check(nxt.board, int(nxt.turn)):
			out.append(int(m))
	return out


## Our turn: can we force mate with checks only, within k of our moves?
static func _mate(st: Dictionary, k: int) -> bool:
	if k <= 0:
		return false
	var key := "%s|%d" % [str(st.board), k]
	if _memo.has(key):
		return bool(_memo[key])
	var found := false
	for m in _checks(st):
		if _after(R.play(st, m), k):
			found = true
			break
	if _memo.size() < MEMO_LIMIT:
		_memo[key] = found
	return found


## Their turn after our check; k = our moves left including the one just made.
static func _after(st: Dictionary, k: int) -> bool:
	var replies: Array = R.legal_moves(st)
	if replies.is_empty():
		return true
	if k < 2:
		return false
	for r in replies:
		if not _mate(R.play(st, int(r)), k - 1):
			return false
	return true
