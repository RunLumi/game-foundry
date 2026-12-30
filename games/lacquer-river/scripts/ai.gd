extends RefCounted
## The computer for Lacquer River (Xiangqi): Pearl (gentle), Walter (fair), Nora (steady), Viktor (sharp), and hints.
## Pure: no UI, no globals, the state is never changed. choose() returns a legal move, or -1. See DESIGN.md.

const R = preload("res://scripts/rules.gd")
const E = preload("res://scripts/ai_eval.gd")

const LEVELS := ["gentle", "fair", "steady", "sharp"]
## Viktor's node budget for one move. Fixed, so the same position gets the same answer on any machine.
const SHARP_BUDGET := 6000
## Nora searches two plies only; the cap is a guard against a runaway position.
const STEADY_BUDGET := 400000
const MATE := 1000000
const BIG := 1 << 40
const MAX_DEPTH := 12
const QUIET_DEPTH := 6
## Material lead (points) from which a repetition is refused, and the lead from which we accept one.
## Level material gets a small contempt: Viktor plays on.
const AHEAD := 150
const REPEAT_WHEN_AHEAD := -600
const REPEAT_LEVEL := -40
## Mixing: how often a level plays like its neighbour. Pearl plays Walter's choice, Walter plays Nora's
## (FAIR_UP) or Pearl's (FAIR_DOWN), Nora plays her own two-ply choice (otherwise Walter's).
## Calibrated against the casual player in tests/test_ai_b.gd and tests/test_ai_c.gd.
const GENTLE_UP := 0.5
const FAIR_UP := 0.1
const FAIR_DOWN := 0.06
const STEADY_OWN := 0.8
## Pearl's chance to see a mate in one when she has one.
const GENTLE_SEES_MATE := 0.3

class Search extends RefCounted:
	## Set from another thread to stop a search early; checked at least every 256 nodes.
	var cancel := false
	var nodes := 0


class Ctx extends RefCounted:
	var search: Search
	var budget := 0
	var nodes := 0
	var abort := false
	## False for the first iterative-deepening depth, so that a move is always found.
	var limited := false
	## Positions already in the game (the state's keys) and the side the search is for.
	var history: Dictionary = {}
	var root := 0
	## Value to the root side of a repetition inside the search.
	var draw := 0


# ---------------------------------------------------------------- public API

static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator, search: Search, budget: int = 0) -> int:
	search.nodes = 0
	if st.over != "":
		return -1
	var legal: Array = R.legal_moves(st)
	if legal.is_empty():
		return -1
	var fixed := _root_values(st, legal)
	var pick := -1
	match level:
		"gentle":
			pick = _pearl(st, legal, rng, fixed) if rng.randf() >= GENTLE_UP else _one_ply(st, legal, rng, fixed)
		"fair":
			var u := rng.randf()
			if u < FAIR_UP:
				pick = _two_ply(st, legal, rng, search, fixed, budget)
			elif u < FAIR_UP + FAIR_DOWN:
				pick = _pearl(st, legal, rng, fixed)
			else:
				pick = _one_ply(st, legal, rng, fixed)
		"steady":
			pick = _two_ply(st, legal, rng, search, fixed, budget) if rng.randf() < STEADY_OWN else _one_ply(st, legal, rng, fixed)
		_:
			pick = _viktor(st, legal, rng, search, fixed, budget)
	return pick if legal.has(pick) else legal[0]


## A strong move for the side to move (Viktor's search), and what it does, checked on the board.
static func hint(st: Dictionary, search: Search, budget: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var m := choose(st, "sharp", rng, search, budget)
	return {"m": m, "kind": E.kind_of(st, m)}


# ---------------------------------------------------------------- shared helpers

## Exact values at the root for moves that end the game (mate or no reply, or a rules ending such as a
## third repetition or the move limit). Other moves are not in the table.
static func _root_values(st: Dictionary, legal: Array) -> Dictionary:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var out := {}
	for m in legal:
		var cap := R.apply_fast(b, m)
		var key := _key(b, 1 - side)
		var rec: Variant = st.keys.get(key)
		var may_end: bool = (rec != null and int((rec as Array)[0]) >= 2) or st.log.size() + 1 >= R.MOVE_LIMIT or st.quiet + 1 >= R.QUIET_LIMIT
		if may_end:
			R.undo_fast(b, m, cap)
			var nxt: Dictionary = R.play(st, m)
			if nxt.over != "":
				out[m] = _ending_value(nxt, side, st)
			continue
		if not _has_legal(b, 1 - side):
			out[m] = MATE
		R.undo_fast(b, m, cap)
	return out


static func _ending_value(nxt: Dictionary, side: int, st: Dictionary) -> int:
	if nxt.winner == side:
		return MATE
	return -MATE if nxt.winner == 1 - side else _draw_value(st)


## What a repetition is worth to the root side: refused when ahead, welcome when behind.
static func _draw_value(st: Dictionary) -> int:
	var lead := E.evaluate(st.board, st.turn)
	if lead > AHEAD:
		return REPEAT_WHEN_AHEAD
	return 0 if lead < -AHEAD else REPEAT_LEVEL


## Value to the side `mover` of a repetition, given the root side's value of one.
static func _repeat_for(ctx: Ctx, mover: int) -> int:
	return ctx.draw if mover == ctx.root else -ctx.draw


## Whether the position reached by a move was already in the game (the key the rules keep).
static func _repeats(ctx: Ctx, b: PackedInt32Array, to_move: int) -> bool:
	return not ctx.history.is_empty() and ctx.history.has(_key(b, to_move))


## Counts a node; true when the search must stop.
static func _spend(ctx: Ctx) -> bool:
	ctx.nodes += 1
	if (ctx.nodes & 255) == 0 and ctx.search.cancel:
		ctx.abort = true
	elif ctx.limited and ctx.nodes >= ctx.budget:
		ctx.abort = true
	return ctx.abort


## Picks one of the best exact values, at random with the seeded rng; returns [value, move].
static func _pick(scored: Array, rng: RandomNumberGenerator) -> Array:
	if scored.is_empty():
		return [-BIG, -1]
	var best := -BIG
	for e in scored:
		if e[2] and int(e[0]) > best:
			best = e[0]
	var ties: Array = []
	for e in scored:
		if e[2] and e[0] == best:
			ties.append(e)
	var chosen: Array = ties[0] if ties.size() == 1 else ties[rng.randi_range(0, ties.size() - 1)]
	return [chosen[0], chosen[1]]


static func _sorted(scored: Array) -> PackedInt32Array:
	scored.sort_custom(func(x, y): return x[0] > y[0])
	var out := PackedInt32Array()
	for e in scored:
		out.append(e[1])
	return out


# ---------------------------------------------------------------- Walter: one ply and an exchange check

static func _one_ply(st: Dictionary, legal: Array, rng: RandomNumberGenerator, fixed: Dictionary) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var scored: Array = []
	for m in legal:
		var v := 0
		if fixed.has(m):
			v = int(fixed[m])
		else:
			var cap := R.apply_fast(b, m)
			var to := R.to_of(m)
			# The material after the move, less what the foe wins back on the square it landed on.
			v = E.evaluate(b, side) - E.see(b, to, 1 - side)
			R.undo_fast(b, m, cap)
		scored.append([v, m, true])
	return _pick(scored, rng)[1]


# ---------------------------------------------------------------- Nora: two plies and an exchange check

static func _two_ply(st: Dictionary, legal: Array, rng: RandomNumberGenerator, search: Search, fixed: Dictionary, budget: int) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var ctx := Ctx.new()
	ctx.search = search
	ctx.budget = budget if budget > 0 else STEADY_BUDGET
	ctx.limited = true
	ctx.history = st.keys
	ctx.root = side
	ctx.draw = _draw_value(st)
	var scored: Array = []
	var alpha := -BIG
	for m in _order(b, side, PackedInt32Array(legal)):
		var v := 0
		var exact := true
		if fixed.has(m):
			v = int(fixed[m])
		else:
			var cap := R.apply_fast(b, m)
			v = _repeat_for(ctx, side) if _repeats(ctx, b, 1 - side) else _after_reply(ctx, b, side, alpha)
			R.undo_fast(b, m, cap)
			if ctx.abort:
				break
			exact = scored.is_empty() or v > alpha
		if exact and v > alpha:
			alpha = v
		scored.append([v, m, exact])
	search.nodes = ctx.nodes
	return _pick(scored, rng)[1]


## Value for us after our move: the foe's worst reply, judged after the exchange on its square.
static func _after_reply(ctx: Ctx, b: PackedInt32Array, us: int, bound: int) -> int:
	var foe := 1 - us
	var replies := _order(b, foe, _legal(b, foe, false))
	if replies.is_empty():
		return MATE - 1
	var worst := BIG
	for r in replies:
		if _spend(ctx):
			return 0
		var to := R.to_of(r)
		var cap := R.apply_fast(b, r)
		var leaf := _leaf(b, us, to, cap)
		R.undo_fast(b, r, cap)
		worst = mini(worst, leaf)
		if worst <= bound:
			break
	return worst


static func _leaf(b: PackedInt32Array, us: int, to: int, cap: int) -> int:
	if R.in_check(b, us) and not _has_legal(b, us):
		return -MATE + 1
	var v := E.evaluate(b, us)
	# The square the foe just took on: what we can win back there.
	if cap > 0:
		v += maxi(0, E.see(b, to, us))
	return v


# ---------------------------------------------------------------- Pearl: a real beginner

## Pearl's own choice: a mate in one some of the time, otherwise greedy and forward, with no care for her
## own pieces. She notices, about half the time, a move that allows the foe a mate in one.
static func _pearl(st: Dictionary, legal: Array, rng: RandomNumberGenerator, fixed: Dictionary) -> int:
	var mates: Array = []
	for m in legal:
		if fixed.get(m, 0) == MATE:
			mates.append(m)
	if not mates.is_empty() and rng.randf() < GENTLE_SEES_MATE:
		return mates[rng.randi_range(0, mates.size() - 1)]
	var notice := rng.randf() < 0.5
	var pick := _weighted(st, legal, rng)
	if notice and E.allows_mate(st.board, pick, st.turn):
		pick = _weighted(st, legal, rng)
	return pick


## Habits of a beginner: captures, forward moves, checks; the rest at random.
static func _weighted(st: Dictionary, legal: Array, rng: RandomNumberGenerator) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var weights: Array = []
	var total := 0.0
	for m in legal:
		var w := _pearl_weight(b, side, m)
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in legal.size():
		r -= float(weights[i])
		if r <= 0.0:
			return legal[i]
	return legal[legal.size() - 1]


static func _pearl_weight(b: PackedInt32Array, side: int, m: int) -> float:
	var fr := R.from_of(m)
	var to := R.to_of(m)
	var w := 1.0
	if b[to] != 0:
		w *= 3.0
	var forward: bool = E.advance(to, side) > E.advance(fr, side)
	if forward:
		w *= 2.0
	var cap := R.apply_fast(b, m)
	if R.in_check(b, 1 - side):
		w *= 1.5
	R.undo_fast(b, m, cap)
	return w


# ---------------------------------------------------------------- Viktor: iterative deepening

static func _viktor(st: Dictionary, legal: Array, rng: RandomNumberGenerator, search: Search, fixed: Dictionary, budget: int) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var ctx := Ctx.new()
	ctx.search = search
	ctx.budget = budget if budget > 0 else SHARP_BUDGET
	ctx.history = st.keys
	ctx.root = side
	ctx.draw = _draw_value(st)
	# A one-ply choice is the answer if not even depth 1 finishes inside the budget.
	var pick := _one_ply(st, legal, rng, fixed)
	var order := _order(b, side, PackedInt32Array(legal))
	for depth in range(1, MAX_DEPTH + 1):
		ctx.limited = true
		var res := _root(ctx, b, side, order, depth, fixed, rng)
		if not res.full:
			break
		pick = res.m
		order = res.order
		if absi(res.v) >= MATE - 1000 or ctx.nodes >= ctx.budget:
			break
	search.nodes = ctx.nodes
	return pick


static func _root(ctx: Ctx, b: PackedInt32Array, side: int, order: PackedInt32Array, depth: int, fixed: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var scored: Array = []
	var alpha := -BIG
	for m in order:
		var v := 0
		if fixed.has(m):
			v = int(fixed[m])
		else:
			var cap := R.apply_fast(b, m)
			v = _repeat_for(ctx, side) if _repeats(ctx, b, 1 - side) else -_ab(ctx, b, 1 - side, depth - 1, -BIG, -alpha, 1)
			R.undo_fast(b, m, cap)
			if ctx.abort:
				return {"full": false}
		# A value at or below alpha is only a bound; it must not tie with the exact best.
		var exact: bool = fixed.has(m) or scored.is_empty() or v > alpha
		if exact and v > alpha:
			alpha = v
		scored.append([v, m, exact])
	var top := _pick(scored, rng)
	return {"full": true, "m": top[1], "v": top[0], "order": _sorted(scored)}


static func _ab(ctx: Ctx, b: PackedInt32Array, side: int, depth: int, alpha: int, beta: int, ply: int) -> int:
	if _spend(ctx):
		return 0
	if depth <= 0:
		return _qs(ctx, b, side, alpha, beta, ply, 0)
	var moves := _order(b, side, _legal(b, side, false))
	if moves.is_empty():
		return -MATE + ply
	var best := -BIG
	for m in moves:
		var cap := R.apply_fast(b, m)
		var v := _repeat_for(ctx, side) if _repeats(ctx, b, 1 - side) else -_ab(ctx, b, 1 - side, depth - 1, -beta, -alpha, ply + 1)
		R.undo_fast(b, m, cap)
		if ctx.abort:
			return 0
		if v > best:
			best = v
			if v > alpha:
				alpha = v
				if alpha >= beta:
					break
	return best


## Quiescence: captures only, or every evasion when the side is in check. Mate is seen here too.
static func _qs(ctx: Ctx, b: PackedInt32Array, side: int, alpha: int, beta: int, ply: int, qd: int) -> int:
	if _spend(ctx):
		return 0
	if R.in_check(b, side):
		if qd >= QUIET_DEPTH:
			return E.evaluate(b, side)
		var evasions := _order(b, side, _legal(b, side, false))
		if evasions.is_empty():
			return -MATE + ply
		return _q_moves(ctx, b, side, evasions, alpha, beta, ply, qd, -BIG)
	var stand := E.evaluate(b, side)
	if qd >= QUIET_DEPTH or stand >= beta:
		return stand
	if stand > alpha:
		alpha = stand
	var caps := _order(b, side, _legal(b, side, true))
	return _q_moves(ctx, b, side, caps, alpha, beta, ply, qd, stand)


static func _q_moves(ctx: Ctx, b: PackedInt32Array, side: int, moves: PackedInt32Array, alpha: int, beta: int, ply: int, qd: int, best: int) -> int:
	for m in moves:
		var cap := R.apply_fast(b, m)
		var v := -_qs(ctx, b, 1 - side, -beta, -alpha, ply + 1, qd + 1)
		R.undo_fast(b, m, cap)
		if ctx.abort:
			return 0
		if v > best:
			best = v
			if v > alpha:
				alpha = v
				if alpha >= beta:
					break
	return best


# ---------------------------------------------------------------- legality and move order

## Legal moves of side (captures only when asked): the pseudo moves that leave its general safe.
static func _legal(b: PackedInt32Array, side: int, captures: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in R.pseudo_moves(b, side, captures):
		var cap := R.apply_fast(b, m)
		var ok := not R.in_check(b, side)
		R.undo_fast(b, m, cap)
		if ok:
			out.append(m)
	return out


static func _has_legal(b: PackedInt32Array, side: int) -> bool:
	for m in R.pseudo_moves(b, side, false):
		var cap := R.apply_fast(b, m)
		var ok := not R.in_check(b, side)
		R.undo_fast(b, m, cap)
		if ok:
			return true
	return false


## Sorted best first: captures by victim, then forward moves.
static func _order(b: PackedInt32Array, side: int, moves: PackedInt32Array) -> PackedInt32Array:
	var keys := PackedInt64Array()
	for m in moves:
		keys.append((_move_score(b, side, m) << 16) | m)
	keys.sort()
	var out := PackedInt32Array()
	out.resize(keys.size())
	var last := keys.size() - 1
	for i in keys.size():
		out[i] = int(keys[last - i] & 0xFFFF)
	return out


@warning_ignore("integer_division")
static func _move_score(b: PackedInt32Array, side: int, m: int) -> int:
	var to := R.to_of(m)
	var fr := R.from_of(m)
	var victim := E.value_at(b[to], to)
	if victim > 0:
		return 100000 + 10 * victim - E.value_at(b[fr], fr) / 10
	return 50000 + maxi(E.advance(to, side) - E.advance(fr, side), 0) * 5


## The position key the rules keep for repetition: board and side to move.
static func _key(b: PackedInt32Array, to_move: int) -> String:
	return R.position_key(b, to_move)
