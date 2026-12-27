extends RefCounted
## "Win in 2, 3 or 4" puzzles: the solid discs move first and can force four in a row within
## that many of their own moves, whatever the answer. The list is made and proven by
## tools/gen_puzzles.c; here the same exact search judges every move the player tries,
## so any winning move is accepted, not only the one in a key.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Data = preload("res://scripts/puzzle_data.gd")


static func count() -> int:
	return Data.LIST.size()


## Moves allowed in puzzle n (1-based).
static func goal(n: int) -> int:
	return int((Data.LIST[clampi(n, 1, count()) - 1] as String).left(1))


static func base_moves(n: int) -> Array:
	var out: Array = []
	for ch in (Data.LIST[clampi(n, 1, count()) - 1] as String).substr(2):
		out.append(int(ch))
	return out


## The puzzle's board as a rules state with the solid player to move.
static func start(n: int) -> Dictionary:
	var moves := base_moves(n)
	return R.restore({"number": 1 if moves.size() % 2 == 0 else 2, "moves": moves})


## Your own moves still allowed in puzzle n at this state.
static func left(n: int, st: Dictionary) -> int:
	return goal(n) - ((st["moves"] as Array).size() - base_moves(n).size() + 1) / 2


# ── the exact search ────────────────────────────────────────────────────────
static func _open(mask: int) -> int:
	return (mask + AI.BOTTOM) & AI.BOARD


## Cells that complete four for the owner of p on this very move.
static func wins_now(p: int, mask: int) -> int:
	return AI.win_cells(p, mask) & _open(mask)


## The owner of p is to move: can they force a win within k of their own moves?
static func forced(p: int, mask: int, k: int) -> bool:
	if wins_now(p, mask) != 0:
		return true
	if k <= 1:
		return false
	for c in AI.ORDER:
		if (mask & AI._top(c)) == 0:
			var bit := (mask + AI._bot(c)) & AI._col(c)
			if holds(p | bit, mask | bit, k - 1):
				return true
	return false


## The owner of p has just moved: do they still win within k moves after every answer?
static func holds(p: int, mask: int, k: int) -> bool:
	if k < 1 or wins_now(p ^ mask, mask) != 0:
		return false
	var mine := wins_now(p, mask)
	if mine != 0:
		# They must fill that cell; with a second one open they cannot.
		return (mine & (mine - 1)) != 0 or forced(p, mask | mine, k)
	var any := false
	for c in AI.ORDER:
		if (mask & AI._top(c)) != 0:
			continue
		any = true
		if not forced(p, mask | ((mask + AI._bot(c)) & AI._col(c)), k):
			return false
	return any


## Judges the solid player's move with `k` moves left, that one included.
## {ok: true}, or {ok: false, reply: the column that stops it, loses: that reply wins for them}.
static func judge(st: Dictionary, col: int, k: int) -> Dictionary:
	var b := AI.bits(st)
	var bit: int = (b[1] + AI._bot(col)) & AI._col(col)
	var p: int = b[0] | bit
	var mask: int = b[1] | bit
	if AI.align(p) or holds(p, mask, k - 1):
		return {"ok": true, "reply": -1, "loses": false}
	var danger := wins_now(p ^ mask, mask)
	for c in AI.ORDER:
		if (mask & AI._top(c)) != 0:
			continue
		var answer := (mask + AI._bot(c)) & AI._col(c)
		if danger != 0:
			if (danger & answer) != 0:
				return {"ok": false, "reply": c, "loses": true}
		elif not forced(p, mask | answer, k - 1):
			return {"ok": false, "reply": c, "loses": false}
	return {"ok": false, "reply": -1, "loses": false}


## A column that keeps the win with `k` moves left, or -1.
static func best(st: Dictionary, k: int) -> int:
	var b := AI.bits(st)
	var now := wins_now(b[0], b[1])
	for c in AI.ORDER:
		if (now & AI._col(c)) != 0:
			return c
	for c in AI.ORDER:
		if R.can_drop(st, c) and judge(st, c, k)["ok"]:
			return c
	return -1


## The ringed player's answer: the one that holds out longest; ties go to the middle.
static func defend(st: Dictionary, k: int) -> int:
	var b := AI.bits(st)
	var p: int = b[0] ^ b[1]
	var pick := -1
	var longest := 0
	for c in AI.ORDER:
		if not R.can_drop(st, c):
			continue
		var mask: int = b[1] | ((b[1] + AI._bot(c)) & AI._col(c))
		var need := 1
		while need <= k and not forced(p, mask, need):
			need += 1
		if need > longest:
			longest = need
			pick = c
	return pick


## Why the hinted column works, as an AI.REASONS key and its arguments. Always true: the
## column keeps the win with `k` moves left.
static func reason(st: Dictionary, col: int, k: int) -> Dictionary:
	var where := R.phrase(col)
	var b := AI.bits(st)
	var bit: int = (b[1] + AI._bot(col)) & AI._col(col)
	var p: int = b[0] | bit
	if AI.align(p):
		return {"key": "win", "args": [where]}
	var open := wins_now(p, b[1] | bit)
	if (open & (open - 1)) != 0:
		return {"key": "double", "args": [where]}
	if open != 0:
		return {"key": "force", "args": [where]}
	return {"key": "quiet", "args": [where, k - 1]}
