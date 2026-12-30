extends RefCounted
## Evaluation for ai.gd: material on the board and in the pockets, king shelter, advancement and a
## static exchange on one square. Pure: nothing passed in is changed. Units are points (a pawn 100).

const R = preload("res://scripts/rules.gd")

## By type. Unturned 1..7; turned 9..15 (tokin, promoted lance, knight, silver, horse, dragon). King 0.
const VALUE := [0, 100, 260, 290, 430, 480, 640, 780, 0, 470, 470, 470, 470, 0, 850, 980]
## A piece in hand is worth a little more than on the board: it can be put down anywhere.
const POCKET_EXTRA := 25
const GUARD_NEAR_KING := 12
const FOE_NEAR_KING := 10
const ADVANCE := 3
## Stands in for a king when it is the attacker of an exchange: it recaptures last, if at all.
const KING_AS_ATTACKER := 10000


static func value(v: int) -> int:
	return VALUE[v & 15] if v != 0 else 0


static func empty_hands() -> Array:
	return [PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])]


## Score for the side to move: positive is good for side.
static func evaluate(board: PackedInt32Array, hands: Array, n: int, side: int) -> int:
	var s := 0
	var king_own := -1
	var king_foe := -1
	for p in n * n:
		var v: int = board[p]
		if v == 0:
			continue
		var t := v & 15
		var owner := v >> 4
		if t == R.KING:
			if owner == side:
				king_own = p
			else:
				king_foe = p
			continue
		var part: int = VALUE[t]
		if t <= R.SILVER:
			part += ADVANCE * _forward(p, owner, n)
		s += part if owner == side else -part
	for t in range(R.PAWN, R.ROOK + 1):
		s += (int(hands[side][t]) - int(hands[1 - side][t])) * (VALUE[t] + POCKET_EXTRA)
	s += _shelter(board, n, king_own, side) - _shelter(board, n, king_foe, 1 - side)
	return s


## Our guards next to the king, and foe pieces within two squares of it.
@warning_ignore("integer_division")
static func _shelter(board: PackedInt32Array, n: int, ks: int, owner: int) -> int:
	if ks < 0:
		return 0
	var r := ks / n
	var c := ks % n
	var s := 0
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			var rr := r + dr
			var cc := c + dc
			if (dr == 0 and dc == 0) or rr < 0 or rr >= n or cc < 0 or cc >= n:
				continue
			var v: int = board[rr * n + cc]
			if v == 0:
				continue
			if (v >> 4) == owner:
				if maxi(absi(dr), absi(dc)) == 1 and _guard(v & 15):
					s += GUARD_NEAR_KING
			else:
				s -= FOE_NEAR_KING
	return s


static func _guard(t: int) -> bool:
	return t == R.SILVER or t == R.GOLD or (t >= 9 and t <= 12) or t == 14 or t == 15


## Rows the piece has still to cover towards the far edge, counted from its own side.
@warning_ignore("integer_division")
static func _forward(p: int, owner: int, n: int) -> int:
	var row := p / n
	return (n - 1 - row) if owner == 0 else row


## Best material the side to move can win by capturing on q, in exchange order (swap-off).
static func see(board: PackedInt32Array, n: int, q: int, side: int) -> int:
	var victim := value(board[q])
	if victim == 0:
		return 0
	var m := cheapest(board, n, q, side)
	if m < 0:
		return 0
	var after := board.duplicate()
	R.apply_fast(after, empty_hands(), m, side)
	return maxi(0, victim - see(after, n, q, 1 - side))


## The capture on q by side with the least valuable piece, or -1.
static func cheapest(board: PackedInt32Array, n: int, q: int, side: int) -> int:
	var best := -1
	var best_v := 1 << 30
	for m in R.pseudo_moves(board, empty_hands(), n, side):
		if R.to_of(m) != q or R.from_of(m) >= R.DROP_BASE:
			continue
		var fr := R.from_of(m)
		var av := KING_AS_ATTACKER if (board[fr] & 15) == R.KING else value(board[fr])
		if av < best_v:
			best_v = av
			best = m
	return best


# ---------------------------------------------------------------- facts about a move

## One kind per move, the first that holds: "mate", "take", "safe", "check", "turn", else "look".
static func kind_of(st: Dictionary, m: int) -> String:
	if m < 0 or st.over != "":
		return "look"
	var n: int = st.n
	var side: int = st.turn
	var nxt: Dictionary = R.play(st, m)
	if nxt.over == "mate" and nxt.winner == side:
		return "mate"
	var b: PackedInt32Array = st.board.duplicate()
	var h := [st.hands[0].duplicate(), st.hands[1].duplicate()]
	var to := R.to_of(m)
	var fr := R.from_of(m)
	var victim := value(b[to]) if fr < R.DROP_BASE else 0
	var hang_before := _hanging(b, n, side)
	var was_check := R.in_check(b, n, side)
	R.apply_fast(b, h, m, side)
	if victim > 0 and victim > see(b, n, to, 1 - side):
		return "take"
	if (was_check and not R.in_check(b, n, side)) or _hanging(b, n, side) < hang_before:
		return "safe"
	if R.in_check(b, n, 1 - side):
		return "check"
	if R.turns(m) and not R.attacked(b, n, to, 1 - side):
		return "turn"
	return "look"


## Our pieces (not the king) that a foe attacks and nothing of ours defends.
static func _hanging(b: PackedInt32Array, n: int, side: int) -> int:
	var c := 0
	for p in n * n:
		var v: int = b[p]
		if v != 0 and (v >> 4) == side and (v & 15) != R.KING and R.attacked(b, n, p, 1 - side) and not R.attacked(b, n, p, side):
			c += 1
	return c


## Hugo ("fair"): one ply and an exchange check. Takes a mate in one about 8 times in 10; sees a threat
## to his own pieces (the foe's best exchange on them) about 8 times in 10; looks no further than his move.
static func fair_move(st: Dictionary, legal: Array, rng: RandomNumberGenerator) -> int:
	var n: int = st.n
	var side: int = st.turn
	var wins: Array = []
	for m in legal:
		var nxt: Dictionary = R.play(st, m)
		if nxt.over != "" and nxt.winner == side:
			wins.append(m)
	if not wins.is_empty() and rng.randf() < 0.8:
		return wins[rng.randi_range(0, wins.size() - 1)]
	var b: PackedInt32Array = st.board.duplicate()
	var h := [st.hands[0].duplicate(), st.hands[1].duplicate()]
	var scored: Array = []
	for m in legal:
		var cap := R.apply_fast(b, h, m, side)
		var score := -evaluate(b, h, n, 1 - side)
		if rng.randf() < 0.8:
			score -= _threat(b, n, side)
		R.undo_fast(b, h, m, side, cap)
		scored.append([score + rng.randi_range(0, 3), m])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	# Every candidate is checked for a mate in one the foe would then have (a threat he sees 8 times in 10).
	for i in scored.size():
		var m: int = scored[i][1]
		var cap := R.apply_fast(b, h, m, side)
		var lost := rng.randf() < 0.8 and _foe_mates(b, h, n, side)
		R.undo_fast(b, h, m, side, cap)
		if not lost:
			return m
	return scored[0][1]


## Whether the foe, to move on this board, has a checking move that leaves us with no legal reply.
static func _foe_mates(b: PackedInt32Array, h: Array, n: int, us: int) -> bool:
	var foe := 1 - us
	for m in R.pseudo_moves(b, h, n, foe):
		var cap := R.apply_fast(b, h, m, foe)
		var mate := R.in_check(b, n, us) and not _has_reply(b, h, n, us)
		R.undo_fast(b, h, m, foe, cap)
		if mate:
			return true
	return false


static func _has_reply(b: PackedInt32Array, h: Array, n: int, side: int) -> bool:
	var ks := R.king_square(b, side)
	for m in R.pseudo_moves(b, h, n, side):
		var cap := R.apply_fast(b, h, m, side)
		var ok := ks < 0 or not R.attacked(b, n, R.to_of(m) if R.from_of(m) == ks else ks, 1 - side)
		R.undo_fast(b, h, m, side, cap)
		if ok:
			return true
	return false


## The most the foe wins by capturing one of our pieces (not the king) that it attacks.
static func _threat(b: PackedInt32Array, n: int, side: int) -> int:
	var worst := 0
	for q in n * n:
		var v: int = b[q]
		if v != 0 and (v >> 4) == side and (v & 15) != R.KING and R.attacked(b, n, q, 1 - side):
			worst = maxi(worst, see(b, n, q, 1 - side))
	return worst


# ---------------------------------------------------------------- Mabel's move facts

## A legal move that gives check, picked at random, or -1.
static func visible_check(b: PackedInt32Array, h: Array, n: int, side: int, legal: Array, rng: RandomNumberGenerator) -> int:
	var cands: Array = []
	for m in legal:
		var cap := R.apply_fast(b, h, m, side)
		if R.in_check(b, n, 1 - side):
			cands.append(m)
		R.undo_fast(b, h, m, side, cap)
	if cands.is_empty():
		return -1
	return cands[rng.randi_range(0, cands.size() - 1)]


## One of her pieces that a foe attacks moves to a square the foe does not attack, or -1.
static func escape(b: PackedInt32Array, h: Array, n: int, side: int, legal: Array, rng: RandomNumberGenerator) -> int:
	var threatened: Array = []
	for p in n * n:
		var v: int = b[p]
		if v != 0 and (v >> 4) == side and (v & 15) != R.KING and R.attacked(b, n, p, 1 - side):
			threatened.append(p)
	var cands: Array = []
	for m in legal:
		var fr := R.from_of(m)
		if fr >= R.DROP_BASE or not threatened.has(fr):
			continue
		var cap := R.apply_fast(b, h, m, side)
		var safe := not R.attacked(b, n, R.to_of(m), 1 - side)
		R.undo_fast(b, h, m, side, cap)
		if safe:
			cands.append(m)
	if cands.is_empty():
		return -1
	return cands[rng.randi_range(0, cands.size() - 1)]


static func allows_mate(b: PackedInt32Array, h: Array, n: int, side: int, m: int) -> bool:
	var cap := R.apply_fast(b, h, m, side)
	var lost := _foe_mates(b, h, n, side)
	R.undo_fast(b, h, m, side, cap)
	return lost
