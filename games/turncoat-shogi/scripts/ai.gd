extends RefCounted
## The computer for Turncoat Shogi: Mabel (gentle), Arlo (steady), Freya (sharp), and hints.
## Pure: no UI, no globals, state never changed. choose() returns a legal move, or -1. See DESIGN.md.

const R = preload("res://scripts/rules.gd")
const E = preload("res://scripts/ai_eval.gd")

const LEVELS := ["gentle", "fair", "steady", "sharp"]
## Freya's node budget for one move. Fixed, so the same position gets the same answer on any machine.
const SHARP_BUDGET := 20000
## Arlo's two-ply search ends long before this; the cap only guards against a runaway position.
const STEADY_BUDGET := 400000
const MATE := 1000000
const BIG := 1 << 40
const MAX_DEPTH := 12
const QUIET_DEPTH := 6
## Material lead (points) from which a repetition draw is refused outright, and the lead from
## which we are content to take one. Level material gets a small contempt: Freya plays on.
const AHEAD := 150
const REPEAT_WHEN_AHEAD := -600
const REPEAT_LEVEL := -40
## Mixing knobs, one per level. Calibrated by sweeping m, h, a with 40 games per seed set on both sets (80 per match).
## Kept: m 0.5, h 0.1, a 0.8. Set 0 and set 1 both fall inside the casual, simple and Arlo-Hugo bands.
const MABEL_FAIR := 0.5   # m: Mabel plays Hugo's choice with this probability, else her beginner choice
const HUGO_ARLO := 0.1    # h: Hugo plays Arlo's two-ply choice with this probability, else his own
const ARLO_ONE_PLY := 0.8 # a: Arlo plays his two-ply choice with this probability, else Hugo's choice
class Search extends RefCounted:
	## Set from another thread to stop a search early; checked at least every 256 nodes.
	var cancel := false
	var nodes := 0

class Ctx extends RefCounted:
	var search: Search
	var budget := 0
	var nodes := 0
	var n := 9
	var abort := false
	## False for the first iterative-deepening depth, so that a move is always found.
	var limited := false
	## Positions already in the game (the state's keys), and the value of a repeat for the mover.
	var history: Dictionary = {}
	var draw := 0

# ---------------------------------------------------------------- public API

static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator, search: Search, budget: int = 0) -> int:
	search.nodes = 0
	if st.over != "":
		return -1
	var legal := R.legal_moves(st)
	if legal.is_empty():
		return -1
	var pick := -1
	match level:
		"gentle":
			pick = E.fair_move(st, legal, rng) if rng.randf() < MABEL_FAIR else _mabel(st, legal, rng)
		"fair":
			pick = _arlo(st, legal, rng, search, budget) if rng.randf() < HUGO_ARLO else E.fair_move(st, legal, rng)
		"steady":
			var fixed := _root_values(st, legal)
			for m in legal:
				if fixed.get(m, 0) == MATE:
					pick = m
			if pick < 0:
				pick = _arlo(st, legal, rng, search, budget) if rng.randf() < ARLO_ONE_PLY else E.fair_move(st, legal, rng)
		_:
			pick = _freya(st, legal, rng, search, budget)
	return pick if legal.has(pick) else legal[0]

## A strong move for the side to move (Freya's search), and what it does, checked on the board.
static func hint(st: Dictionary, search: Search, budget: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var m := choose(st, "sharp", rng, search, budget)
	return {"m": m, "kind": E.kind_of(st, m)}

# ---------------------------------------------------------------- shared search helpers

static func _hands_copy(hands: Array) -> Array:
	return [hands[0].duplicate(), hands[1].duplicate()]

## Game-ending moves at the root: a win (checkmate or no legal move) or a loss for us; a repetition
## that can end the game, or the move limit, is judged by the rules' own replay. Other moves are not in it.
static func _root_values(st: Dictionary, legal: Array) -> Dictionary:
	var side: int = st.turn
	var n: int = st.n
	var b: PackedInt32Array = st.board.duplicate()
	var h := _hands_copy(st.hands)
	var out := {}
	for m in legal:
		var cap := R.apply_fast(b, h, m, side)
		var rec: Variant = st.keys.get(R._key(b, h, 1 - side))
		var may_end: bool = (rec != null and int(rec[0]) >= 3) or st.log.size() + 1 >= R.MOVE_LIMIT
		if may_end:
			R.undo_fast(b, h, m, side, cap)
			var nxt: Dictionary = R.play(st, m)
			if nxt.over != "":
				out[m] = _ending_value(nxt, side, st)
			continue
		if not _has_legal(b, h, n, 1 - side, 2):
			out[m] = MATE
		R.undo_fast(b, h, m, side, cap)
	return out

static func _ending_value(nxt: Dictionary, side: int, st: Dictionary) -> int:
	if nxt.winner == side:
		return MATE
	return -MATE if nxt.winner == 1 - side else _draw_value(st)

## What a repetition is worth to the side that makes it: refused when ahead, welcome when behind.
static func _draw_value(st: Dictionary) -> int:
	var lead := E.evaluate(st.board, st.hands, st.n, st.turn)
	if lead > AHEAD:
		return REPEAT_WHEN_AHEAD
	return 0 if lead < -AHEAD else REPEAT_LEVEL

## Whether the position reached by a move was already in the game (the same key the rules keep).
static func _repeats(ctx: Ctx, b: PackedInt32Array, h: Array, to_move: int) -> bool:
	return not ctx.history.is_empty() and ctx.history.has(R._key(b, h, to_move))

## Counts a node; true when the search must stop.
static func _spend(ctx: Ctx) -> bool:
	ctx.nodes += 1
	if (ctx.nodes & 255) == 0 and ctx.search.cancel:
		ctx.abort = true
	elif ctx.limited and ctx.nodes >= ctx.budget:
		ctx.abort = true
	return ctx.abort

## Picks one of the best exact values, at random with the seeded rng; [move, value].
static func _pick(scored: Array, rng: RandomNumberGenerator) -> Array:
	if scored.is_empty():
		return [-1, -BIG]
	var best := -BIG
	for e in scored:
		if e[2] and int(e[0]) > best:
			best = e[0]
	var ties: Array = []
	for e in scored:
		if e[2] and e[0] == best:
			ties.append(e)
	var chosen: Array = ties[0] if ties.size() == 1 else ties[rng.randi_range(0, ties.size() - 1)]
	return [chosen[1], chosen[0]]

static func _sorted(scored: Array) -> PackedInt32Array:
	scored.sort_custom(func(x, y): return x[0] > y[0])
	var out := PackedInt32Array()
	for e in scored:
		out.append(e[1])
	return out

# ---------------------------------------------------------------- Freya: iterative deepening

static func _freya(st: Dictionary, legal: Array, rng: RandomNumberGenerator, search: Search, budget: int) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var h := _hands_copy(st.hands)
	var fixed := _root_values(st, legal)
	var ctx := Ctx.new()
	ctx.search = search
	ctx.budget = budget if budget > 0 else SHARP_BUDGET
	ctx.n = st.n
	ctx.history = st.keys
	ctx.draw = _draw_value(st)
	var order := _order(b, st.n, side, PackedInt32Array(legal))
	var pick := -1
	for depth in range(1, MAX_DEPTH + 1):
		ctx.limited = depth > 1
		var res := _root(ctx, b, h, side, order, depth, fixed, rng)
		if not res.full:
			break
		pick = res.m
		order = res.order
		if res.v >= MATE - 1000 or ctx.nodes >= ctx.budget:
			break
	search.nodes = ctx.nodes
	return pick

static func _root(ctx: Ctx, b: PackedInt32Array, h: Array, side: int, order: PackedInt32Array, depth: int, fixed: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var scored: Array = []
	var alpha := -BIG
	for m in order:
		var v := 0
		if fixed.has(m):
			v = int(fixed[m])
		else:
			var cap := R.apply_fast(b, h, m, side)
			v = ctx.draw if _repeats(ctx, b, h, 1 - side) else -_ab(ctx, b, h, 1 - side, depth - 1, -BIG, -alpha, 1)
			R.undo_fast(b, h, m, side, cap)
			if ctx.abort:
				return {"full": false}
		# A value at or below alpha is only a bound; it must not tie with the exact best.
		var exact: bool = fixed.has(m) or scored.is_empty() or v > alpha
		if exact and v > alpha:
			alpha = v
		scored.append([v, m, exact])
	var top := _pick(scored, rng)
	return {"full": true, "m": top[0], "v": top[1], "order": _sorted(scored)}

static func _ab(ctx: Ctx, b: PackedInt32Array, h: Array, side: int, depth: int, alpha: int, beta: int, ply: int) -> int:
	if _spend(ctx):
		return 0
	if depth <= 0:
		return _qs(ctx, b, h, side, alpha, beta, ply, 0)
	var moves := _order(b, ctx.n, side, _legal(b, h, ctx.n, side, false))
	if moves.is_empty():
		return -MATE + ply
	var best := -BIG
	for m in moves:
		var cap := R.apply_fast(b, h, m, side)
		var v := ctx.draw if _repeats(ctx, b, h, 1 - side) else -_ab(ctx, b, h, 1 - side, depth - 1, -beta, -alpha, ply + 1)
		R.undo_fast(b, h, m, side, cap)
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
static func _qs(ctx: Ctx, b: PackedInt32Array, h: Array, side: int, alpha: int, beta: int, ply: int, qd: int) -> int:
	if _spend(ctx):
		return 0
	var n: int = ctx.n
	if R.in_check(b, n, side):
		if qd >= QUIET_DEPTH:
			return E.evaluate(b, h, n, side)
		var evasions := _order(b, n, side, _legal(b, h, n, side, false))
		if evasions.is_empty():
			return -MATE + ply
		return _q_moves(ctx, b, h, side, evasions, alpha, beta, ply, qd, -BIG)
	var stand := E.evaluate(b, h, n, side)
	if qd >= QUIET_DEPTH or stand >= beta:
		return stand
	if stand > alpha:
		alpha = stand
	var caps := _order(b, n, side, _legal(b, h, n, side, true))
	return _q_moves(ctx, b, h, side, caps, alpha, beta, ply, qd, stand)

static func _q_moves(ctx: Ctx, b: PackedInt32Array, h: Array, side: int, moves: PackedInt32Array, alpha: int, beta: int, ply: int, qd: int, best: int) -> int:
	for m in moves:
		var cap := R.apply_fast(b, h, m, side)
		var v := -_qs(ctx, b, h, 1 - side, -beta, -alpha, ply + 1, qd + 1)
		R.undo_fast(b, h, m, side, cap)
		if ctx.abort:
			return 0
		if v > best:
			best = v
			if v > alpha:
				alpha = v
				if alpha >= beta:
					break
	return best

# ---------------------------------------------------------------- Arlo: two plies and an exchange check

static func _arlo(st: Dictionary, legal: Array, rng: RandomNumberGenerator, search: Search, budget: int) -> int:
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var h := _hands_copy(st.hands)
	var fixed := _root_values(st, legal)
	var ctx := Ctx.new()
	ctx.search = search
	ctx.budget = budget if budget > 0 else STEADY_BUDGET
	ctx.n = st.n
	ctx.limited = true
	ctx.history = st.keys
	ctx.draw = _draw_value(st)
	var scored: Array = []
	var alpha := -BIG
	for m in _order(b, st.n, side, PackedInt32Array(legal)):
		var v := 0
		var exact := true
		if fixed.has(m):
			v = int(fixed[m])
		else:
			var cap := R.apply_fast(b, h, m, side)
			v = ctx.draw if _repeats(ctx, b, h, 1 - side) else _after_reply(ctx, b, h, st.n, side, alpha)
			R.undo_fast(b, h, m, side, cap)
			if ctx.abort:
				break
			exact = scored.is_empty() or v > alpha
		if exact and v > alpha:
			alpha = v
		scored.append([v, m, exact])
	search.nodes = ctx.nodes
	return _pick(scored, rng)[0]

## Value for us after our move: the foe's worst reply, judged at once after the exchange on its square.
static func _after_reply(ctx: Ctx, b: PackedInt32Array, h: Array, n: int, us: int, bound: int) -> int:
	var foe := 1 - us
	var replies := _order(b, n, foe, _legal(b, h, n, foe, false))
	if replies.is_empty():
		return MATE - 1
	var worst := BIG
	for r in replies:
		if _spend(ctx):
			return 0
		var to := R.to_of(r)
		var cap := R.apply_fast(b, h, r, foe)
		var leaf := _leaf(b, h, n, us, to, cap)
		R.undo_fast(b, h, r, foe, cap)
		worst = mini(worst, leaf)
		if worst <= bound:
			break
	return worst

static func _leaf(b: PackedInt32Array, h: Array, n: int, us: int, to: int, cap: int) -> int:
	if R.in_check(b, n, us) and not _has_legal(b, h, n, us, 2):
		return -MATE + 1
	var v := E.evaluate(b, h, n, us)
	# Arlo misses the exchange on about one square in five (a two-step threat now and then).
	if cap > 0 and (to * 7 + cap) % 5 != 0:
		v += maxi(0, E.see(b, n, to, us))
	return v

# ---------------------------------------------------------------- legality and move order

static func _king_after(m: int, ks: int) -> int:
	return R.to_of(m) if R.from_of(m) == ks else ks

## Legal moves of side (captures only when asked). A pawn drop that mates is not legal.
static func _legal(b: PackedInt32Array, h: Array, n: int, side: int, captures: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ks := R.king_square(b, side)
	for m in R.pseudo_moves(b, h, n, side):
		if captures and (R.from_of(m) >= R.DROP_BASE or b[R.to_of(m)] == 0):
			continue
		if _is_legal(b, h, n, side, m, _king_after(m, ks), 2):
			out.append(m)
	return out

static func _has_legal(b: PackedInt32Array, h: Array, n: int, side: int, deep: int) -> bool:
	var ks := R.king_square(b, side)
	for m in R.pseudo_moves(b, h, n, side):
		if _is_legal(b, h, n, side, m, _king_after(m, ks), deep):
			return true
	return false

static func _is_legal(b: PackedInt32Array, h: Array, n: int, side: int, m: int, ks_after: int, deep: int) -> bool:
	var cap := R.apply_fast(b, h, m, side)
	var ok := ks_after < 0 or not R.attacked(b, n, ks_after, 1 - side)
	if ok and deep > 0 and R.type_of_drop(m) == R.PAWN:
		var ko := R.king_square(b, 1 - side)
		ok = ko < 0 or not R.attacked(b, n, ko, side) or _has_legal(b, h, n, 1 - side, deep - 1)
	R.undo_fast(b, h, m, side, cap)
	return ok

## Sorted best first: captures by victim, turning over, drops near the enemy king, then the rest.
static func _order(b: PackedInt32Array, n: int, side: int, moves: PackedInt32Array) -> PackedInt32Array:
	var ke := R.king_square(b, 1 - side)
	var keys := PackedInt64Array()
	for m in moves:
		keys.append((_move_score(b, n, side, m, ke) << 16) | m)
	keys.sort()
	var out := PackedInt32Array()
	out.resize(keys.size())
	var last := keys.size() - 1
	for i in keys.size():
		out[i] = int(keys[last - i] & 0xFFFF)
	return out

static func _move_score(b: PackedInt32Array, n: int, side: int, m: int, ke: int) -> int:
	var to := R.to_of(m)
	var fr := R.from_of(m)
	if fr >= R.DROP_BASE:
		var near := 0 if ke < 0 else 9 - _dist(to, ke, n)
		return 30000 + 10 * (fr - R.DROP_BASE) + near * 100
	var victim := E.value(b[to])
	if victim > 0:
		return 100000 + 10 * victim - E.value(b[fr]) / 10
	var s := 50000 if R.turns(m) else 0
	var fwd := (_row(fr, n) - _row(to, n)) if side == 0 else (_row(to, n) - _row(fr, n))
	return s + maxi(fwd, 0) * 5

@warning_ignore("integer_division")
static func _row(p: int, n: int) -> int:
	return p / n

static func _dist(p: int, q: int, n: int) -> int:
	return maxi(absi(_row(p, n) - _row(q, n)), absi(p % n - q % n))

# ---------------------------------------------------------------- Mabel: a real beginner

## Mabel: a beginner. Sees a mate in one about 3 times in 10, checks and captures near her last move;
## forgets her pocket for four moves in twelve; answers check without looking for the best answer.
static func _mabel(st: Dictionary, legal: Array, rng: RandomNumberGenerator) -> int:
	var n: int = st.n
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var h := _hands_copy(st.hands)
	var fixed := _root_values(st, legal)
	var mates: Array = []
	for m in legal:
		if fixed.get(m, 0) == MATE:
			mates.append(m)
	if not mates.is_empty() and rng.randf() < 0.2:
		return mates[rng.randi_range(0, mates.size() - 1)]
	if R.in_check(b, n, side):
		var checkers: Array = R.checkers(st)
		for m in legal:
			if checkers.has(R.to_of(m)) and R.from_of(m) < R.DROP_BASE:
				return m
		return legal[rng.randi_range(0, legal.size() - 1)]
	if rng.randf() < 0.4:
		var chk := E.visible_check(b, h, n, side, legal, rng)
		if chk >= 0:
			return chk
	var near := _last_own_to(st)
	var best_take := -1
	var best_v := 0
	for m in legal:
		var to := R.to_of(m)
		if R.from_of(m) >= R.DROP_BASE or E.value(b[to]) == 0:
			continue
		if near >= 0 and _dist(to, near, n) > 2:
			continue
		if E.value(b[to]) > best_v:
			best_v = E.value(b[to])
			best_take = m
	if best_take >= 0 and rng.randf() < 0.6:
		return best_take
	if rng.randf() < 0.5:
		var esc := E.escape(b, h, n, side, legal, rng)
		if esc >= 0:
			return esc
	var forget := ((st.log.size() as int) >> 2) % 3 == 1
	var pick := _weighted(st, b, h, legal, rng, rng.randf() < 0.5, forget)
	# She notices that a move leaves her king open to mate in one about half the time.
	if rng.randf() < 0.5 and E.allows_mate(b, h, n, side, pick):
		pick = _weighted(st, b, h, legal, rng, rng.randf() < 0.5, forget)
	return pick

## Our last move's destination (the square she last moved to), or -1 when she has not moved yet.
static func _last_own_to(st: Dictionary) -> int:
	var log: Array = st.log
	return R.to_of(int(log[log.size() - 2])) if log.size() >= 2 else -1

## A person's habits: captures, forward moves, development and turning over; no shuffling back.
static func _weighted(st: Dictionary, b: PackedInt32Array, h: Array, legal: Array, rng: RandomNumberGenerator, notice: bool, forget: bool) -> int:
	var prev := -1
	var log: Array = st.log
	if log.size() >= 2:
		prev = int(log[log.size() - 2])
	var weights: Array = []
	var total := 0.0
	for m in legal:
		var w := _mabel_weight(b, h, st.n, st.turn, m, prev, notice, forget)
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in legal.size():
		r -= float(weights[i])
		if r <= 0.0:
			return legal[i]
	return legal[legal.size() - 1]

static func _mabel_weight(b: PackedInt32Array, h: Array, n: int, side: int, m: int, prev: int, notice: bool, forget: bool) -> float:
	var fr := R.from_of(m)
	var to := R.to_of(m)
	var w := 1.0
	if fr >= R.DROP_BASE:
		w *= 0.0 if forget else 1.6
	else:
		if E.value(b[to]) > 0:
			w *= 3.0
		var fr_row := _row(fr, n)
		var to_row := _row(to, n)
		var forward: bool = to_row < fr_row if side == 0 else to_row > fr_row
		if forward:
			w *= 2.0
		if fr_row == (n - 1 if side == 0 else 0):
			w *= 1.4
		if R.turns(m):
			w *= 1.3
		if (b[fr] & 15) == R.KING:
			w *= 0.5
		if prev >= 0 and R.from_of(prev) < R.DROP_BASE and fr == R.to_of(prev) and to == R.from_of(prev):
			w *= 0.05
	var cap := R.apply_fast(b, h, m, side)
	if notice and R.attacked(b, n, to, 1 - side) and not R.attacked(b, n, to, side):
		w *= 0.3
	R.undo_fast(b, h, m, side, cap)
	return w
