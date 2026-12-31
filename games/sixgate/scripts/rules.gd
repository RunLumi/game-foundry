extends RefCounted
## Sixgate rules: Ludo, pure and without any screen. A game is its set-up (config) and its
## log; everything else is rebuilt from them by replay(). The dice are not state: die number
## i of a game is die_at(seed, i), whoever rolls it. See DESIGN.md › Rules as built.
##
## A token's place is its progress: YARD (-1), 0 (its start square) to 50 on the shared loop,
## 51 to 55 in its own home column, HOME (56).

const SIDES := 4
const TRACK := 52
const LAST := 50
const HOME := 56
const YARD := -1
const ROLL := 9  # a log entry: the die was rolled. Any other entry is the token that moved.
const STARTS := [0, 13, 26, 39]
const STARS := [8, 21, 34, 47]
const MAX_LOG := 20000

## The loop on a 15 x 15 grid, clockwise from side 0's start square.
const TRACK_CELLS: Array[Vector2i] = [
	Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6),
	Vector2i(6, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1), Vector2i(6, 0),
	Vector2i(7, 0),
	Vector2i(8, 0), Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5),
	Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6), Vector2i(12, 6), Vector2i(13, 6), Vector2i(14, 6),
	Vector2i(14, 7),
	Vector2i(14, 8), Vector2i(13, 8), Vector2i(12, 8), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 8),
	Vector2i(8, 9), Vector2i(8, 10), Vector2i(8, 11), Vector2i(8, 12), Vector2i(8, 13), Vector2i(8, 14),
	Vector2i(7, 14),
	Vector2i(6, 14), Vector2i(6, 13), Vector2i(6, 12), Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9),
	Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8),
	Vector2i(0, 7),
	Vector2i(0, 6),
]
## Each side's home column runs from the rim towards the middle: first cell and step.
const COLUMN_FROM: Array[Vector2i] = [Vector2i(1, 7), Vector2i(7, 1), Vector2i(13, 7), Vector2i(7, 13)]
const COLUMN_STEP: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const HOME_CELLS: Array[Vector2i] = [Vector2i(6, 7), Vector2i(7, 6), Vector2i(8, 7), Vector2i(7, 8)]
## Top-left cell of each side's yard (6 x 6 cells) and the four places in it.
const YARD_CORNER: Array[Vector2i] = [Vector2i(0, 0), Vector2i(9, 0), Vector2i(9, 9), Vector2i(0, 9)]
const YARD_SPOTS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(3, 1), Vector2i(1, 3), Vector2i(3, 3)]


# ── the dice ────────────────────────────────────────────────────────────────
## Die number `index` of the game with this seed: 1 to 6. It depends on nothing else: not on
## the side that rolls, not on the board, not on what was chosen before.
static func die_at(game_seed: int, index: int) -> int:
	var x := (game_seed * 0x9E3779B1 + index * 0x85EBCA6B + 0x165667B1) & 0xFFFFFFFF
	x ^= x >> 16
	x = (x * 0x7FEB352D) & 0xFFFFFFFF
	x ^= x >> 15
	x = (x * 0x846CA68B) & 0xFFFFFFFF
	x ^= x >> 16
	# 2^32 is not a multiple of 6: drop the top four values so every face is exactly as likely.
	if x >= 4294967292:
		return die_at(game_seed ^ 0x5BD1E995, index + 0x2545F491)
	return 1 + x % 6


# ── set-up ──────────────────────────────────────────────────────────────────
## {} when the set-up is not a game: fewer than two sides, tokens other than 2 or 4, or an
## empty seat to start. `head`: each side begins with one token on its start square.
static func new_game(game_seed: int, active: Array, tokens: int, blocks: bool, head: bool, first: int) -> Dictionary:
	if active.size() != SIDES or active.count(true) < 2 or not tokens in [2, 4] or first < 0 or first >= SIDES or not active[first]:
		return {}
	var pos: Array = []
	for s in SIDES:
		var row: Array = []
		if active[s]:
			for t in tokens:
				row.append(0 if head and t == 0 else YARD)
		pos.append(row)
	return {"seed": game_seed, "active": active.duplicate(), "n": tokens, "blocks": blocks, "head": head, "first": first,
		"jumps": [], "pos": pos, "turn": first, "rolls": 0, "die": 0, "sixes": 0, "log": [], "winner": -1,
		"counts": [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]], "last": {}}


static func config(st: Dictionary) -> Dictionary:
	return {"seed": st["seed"], "active": st["active"].duplicate(), "n": st["n"], "blocks": st["blocks"], "head": st["head"], "first": st["first"],
		"jumps": st["jumps"].duplicate(true)}


## The seed in force for the next roll. A game brought back from a backup gets a new seed
## from that roll on (see rejump), so the dice it had to come are gone.
static func _seed_now(st: Dictionary) -> int:
	var game_seed: int = st["seed"]
	for j in st["jumps"]:
		if int(j[0]) <= int(st["rolls"]):
			game_seed = int(j[1])
	return game_seed


## The same game with new dice from the next roll on. The die already rolled stays.
static func rejump(st: Dictionary, new_seed: int) -> Dictionary:
	var out := st.duplicate(true)
	out["jumps"] = out["jumps"].filter(func(j: Array) -> bool: return int(j[0]) < int(out["rolls"]))
	out["jumps"].append([int(out["rolls"]), new_seed])
	return out


## [] or pairs [roll number, seed] with rising roll numbers; null when damaged.
static func _clean_jumps(raw: Variant) -> Variant:
	if raw == null:
		return []
	if not raw is Array or raw.size() > 200:
		return null
	var out: Array = []
	var last := -1
	for j in raw:
		if not j is Array or j.size() != 2 or not _whole(j[0]) or not _whole(j[1]) or int(j[0]) <= last:
			return null
		last = int(j[0])
		out.append([int(j[0]), int(j[1])])
	return out


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and float(v) == floorf(float(v)) and absf(float(v)) < 9.0e15


## The game a set-up and a log make, or {} when either is damaged or a step is not legal.
static func replay(cfg: Variant, moves: Variant) -> Dictionary:
	if not cfg is Dictionary or not moves is Array or moves.size() > MAX_LOG:
		return {}
	var a: Variant = cfg.get("active")
	if not _whole(cfg.get("seed")) or not _whole(cfg.get("n")) or not _whole(cfg.get("first")) or not a is Array \
			or not cfg.get("blocks") is bool or not cfg.get("head") is bool or a.any(func(v: Variant) -> bool: return not v is bool):
		return {}
	var st := new_game(int(cfg["seed"]), a, int(cfg["n"]), cfg["blocks"], cfg["head"], int(cfg["first"]))
	var jumps: Variant = _clean_jumps(cfg.get("jumps"))
	if st.is_empty() or jumps == null:
		return {}
	st["jumps"] = jumps
	for m in moves:
		if not _whole(m):
			return {}
		var next := roll(st) if int(m) == ROLL else move(st, int(m))
		if next == st:
			return {}
		st = next
	return st


# ── the board ───────────────────────────────────────────────────────────────
## The loop square under a token, or -1 in the yard, the home column or home.
static func square_of(side: int, progress: int) -> int:
	return (STARTS[side] + progress) % TRACK if progress >= 0 and progress <= LAST else -1


static func is_safe(square: int) -> bool:
	return square in STARTS or square in STARS


## The grid cell of a token. `slot` picks its place in the yard.
static func cell_of(side: int, progress: int, slot: int) -> Vector2i:
	if progress == YARD:
		return YARD_CORNER[side] + YARD_SPOTS[slot % 4] + Vector2i(0, 0)
	if progress <= LAST:
		return TRACK_CELLS[square_of(side, progress)]
	if progress < HOME:
		return COLUMN_FROM[side] + COLUMN_STEP[side] * (progress - LAST - 1)
	return HOME_CELLS[side]


static func is_over(st: Dictionary) -> bool:
	return st.is_empty() or st["winner"] >= 0


static func winner(st: Dictionary) -> int:
	return st["winner"]


static func home_count(st: Dictionary, side: int) -> int:
	return st["pos"][side].count(HOME)


static func next_side(st: Dictionary, side: int) -> int:
	for i in range(1, SIDES + 1):
		if st["active"][(side + i) % SIDES]:
			return (side + i) % SIDES
	return side


## How many tokens of `side` stand on a loop square.
static func count_on(st: Dictionary, side: int, square: int) -> int:
	var n := 0
	for p in st["pos"][side]:
		n += 1 if square_of(side, p) == square else 0
	return n


## With the blocks rule on: two tokens of another colour on a square that is not safe.
static func blocked(st: Dictionary, side: int, square: int) -> bool:
	if not st["blocks"] or is_safe(square):
		return false
	for other in SIDES:
		if other != side and count_on(st, other, square) >= 2:
			return true
	return false


static func can_move(st: Dictionary, side: int, token: int, die: int) -> bool:
	var p: int = st["pos"][side][token]
	if p == HOME:
		return false
	if p == YARD:
		return die == 6
	if p + die > HOME:
		return false
	for step in range(1, die + 1):
		if p + step <= LAST and blocked(st, side, square_of(side, p + step)):
			return false
	return true


## The tokens of the side to move that the rolled die can move.
static func legal(st: Dictionary) -> Array:
	var out: Array = []
	if is_over(st) or st["die"] == 0:
		return out
	var side: int = st["turn"]
	for t in st["pos"][side].size():
		if can_move(st, side, t, st["die"]):
			out.append(t)
	return out


## legal() with tokens that stand in the same place counted once: the real choices.
static func choices(st: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	for t in legal(st):
		var p: int = st["pos"][st["turn"]][t]
		if not seen.has(p):
			seen[p] = true
			out.append(t)
	return out


## What moving `token` with the rolled die would do: {"token", "from", "to", "square",
## "path" (every progress it steps on), "kind", "captured" ([side, token] pairs)}.
## kind: "home", "capture", "enter", "block", "safe" or "move". {} when it may not move.
static func preview(st: Dictionary, token: int) -> Dictionary:
	if not token in legal(st):
		return {}
	var side: int = st["turn"]
	var from: int = st["pos"][side][token]
	var to: int = 0 if from == YARD else from + int(st["die"])
	var path: Array = [0] if from == YARD else range(from + 1, to + 1)
	var square := square_of(side, to)
	var captured: Array = []
	if square >= 0 and not is_safe(square):
		for other in SIDES:
			if other != side:
				for t in st["pos"][other].size():
					if square_of(other, st["pos"][other][t]) == square:
						captured.append([other, t])
	var kind := "move"
	if to == HOME:
		kind = "home"
	elif not captured.is_empty():
		kind = "capture"
	elif from == YARD:
		kind = "enter"
	elif st["blocks"] and square >= 0 and not is_safe(square) and count_on(st, side, square) >= 1:
		kind = "block"
	elif square < 0 or is_safe(square):
		kind = "safe"
	return {"token": token, "from": from, "to": to, "square": square, "path": path, "kind": kind, "captured": captured}


# ── a turn ──────────────────────────────────────────────────────────────────
## Rolls the next die for the side to move. Returns `st` itself when no roll is due.
## "last" says what happened: "roll" (a move is waited for), "stuck" (no token can use it)
## or "forfeit" (the third six in a row).
static func roll(st: Dictionary) -> Dictionary:
	if is_over(st) or st["die"] != 0:
		return st
	var out := st.duplicate(true)
	out.erase("prev")
	var side: int = out["turn"]
	var seed_now := _seed_now(out)
	var d := die_at(seed_now, out["rolls"])
	out["rolls"] += 1
	out["counts"][side][d - 1] += 1
	out["log"].append(ROLL)
	out["sixes"] = int(out["sixes"]) + 1 if d == 6 else 0
	out["last"] = {"kind": "roll", "side": side, "die": d}
	if out["sixes"] >= 3:
		out["last"]["kind"] = "forfeit"
		_pass(out)
		return out
	out["die"] = d
	if legal(out).is_empty():
		out["last"]["kind"] = "stuck"
		out["die"] = 0
		if d != 6:
			_pass(out)
	return out


static func _pass(out: Dictionary) -> void:
	out["turn"] = next_side(out, out["turn"])
	out["sixes"] = 0
	out["die"] = 0


## Moves a token with the rolled die. Returns `st` itself when that is not legal.
static func move(st: Dictionary, token: int) -> Dictionary:
	var pv := preview(st, token)
	if pv.is_empty():
		return st
	var out := st.duplicate(true)
	out["prev"] = st.duplicate(true)  # the game just before this move, for take_back()
	out["prev"].erase("prev")
	var side: int = out["turn"]
	var d: int = out["die"]
	out["pos"][side][token] = pv["to"]
	for c in pv["captured"]:
		out["pos"][c[0]][c[1]] = YARD
	out["log"].append(token)
	out["last"] = {"kind": "move", "side": side, "die": d, "token": token, "from": pv["from"], "to": pv["to"],
		"what": pv["kind"], "captured": pv["captured"].duplicate(true)}
	out["die"] = 0
	if home_count(out, side) == out["n"]:
		out["winner"] = side
	elif d != 6:
		_pass(out)
	return out


# ── taking a move back ──────────────────────────────────────────────────────
## Only the last move, only while no die has been rolled since, only when there was a real
## choice, and not after the end. The die it was made with stays: nothing is rolled again.
static func can_take_back(st: Dictionary) -> bool:
	if is_over(st) or not st.has("prev") or st["log"].is_empty() or st["log"][-1] == ROLL:
		return false
	return choices(st["prev"]).size() >= 2


static func take_back(st: Dictionary) -> Dictionary:
	return st["prev"].duplicate(true) if can_take_back(st) else st
