extends RefCounted
## Exact search of the strict part of a hand (talon used up or closed), when both hands are known.
## Hands are bit sets (bit c = card c). Values are game points for the side named, + won, - lost.
## Both sides go out the moment they may (never worse than waiting) and show every marriage they lead.
## `m` says who must call 66 itself ("Count my points" off): bit 0 the leader, bit 1 the follower.
## Such a side can only go out on lead, so a 66 reached with the very last trick is worth nothing
## to it: the hand then ends as the rules end it (last trick wins 1; a closer has failed).
## Make one with Endgame.new(), set the five fields, then call root_lead or root_follow.

const P: Array[int] = [2, 3, 4, 10, 11]
## Leads are tried aces first: a good card early lets the search drop the rest sooner.
const BY_RANK: Array[int] = [4, 9, 14, 19, 3, 8, 13, 18, 2, 7, 12, 17, 1, 6, 11, 16, 0, 5, 10, 15]

var trump := 0
var snap_points := 0      ## closed hand: the closer's opponent's counted points when it closed
var snap_tricks := 0      ## and its tricks
var tournament := false
var nodes := 0            ## positions looked at (the cost measure, the same on every machine)


static func mask_of(cards: Array) -> int:
	var m := 0
	for c: int in cards:
		m |= 1 << c
	return m


static func cards_of(mask: int) -> Array:
	var out: Array = []
	for c in 20:
		if mask & (1 << c):
			out.append(c)
	return out


## Cards of `hand` that may answer the lead `c`.
func replies(hand: int, c: int) -> int:
	var suit_mask := 31 << ((c / 5) * 5)
	var same := hand & suit_mask
	if same != 0:
		var higher := same & ~((2 << c) - 1)
		return higher if higher != 0 else same
	var trumps := hand & (31 << (trump * 5))
	return trumps if trumps != 0 else hand


## wcl: 0 nobody closed, 1 the winner is the closer, 2 the loser is the closer.
func _gp(wcl: int, loser_score: int, loser_tricks: int) -> int:
	if wcl == 2:
		return 3 if snap_tricks == 0 else 2
	if wcl == 1 and not tournament:
		loser_score = snap_points
		loser_tricks = snap_tricks
	if loser_tricks == 0:
		return 3
	return 2 if loser_score < 33 else 1


## Value for the leader. p = trick points, t = tricks, q = shown marriage points (count when t > 0).
## cl: 0 nobody closed, 1 the leader closed, 2 the follower closed.
func lead(hl: int, hf: int, pl: int, pf: int, tl: int, tf: int, ql: int, qf: int, cl: int, alpha: int, beta: int, m: int = 0) -> int:
	nodes += 1
	# What the leader can still win or lose at most and at least: the loser's tricks and points never
	# go down, so the 1/2/3 scale only tightens. A window outside that range is cut at once.
	var pen := 3 if snap_tricks == 0 else 2
	var hi := pen
	var lo := -pen
	if cl != 2:
		if cl == 1 and not tournament:
			hi = 3 if snap_tricks == 0 else (2 if snap_points < 33 else 1)
		else:
			hi = 3 if tf == 0 else (2 if pf + qf < 33 else 1)
	if cl != 1:
		if cl == 2 and not tournament:
			lo = -(3 if snap_tricks == 0 else (2 if snap_points < 33 else 1))
		else:
			lo = -(3 if tl == 0 else (2 if pl + ql < 33 else 1))
	if beta > hi:
		beta = hi
		if alpha >= beta:
			return beta
	if alpha < lo:
		alpha = lo
		if alpha >= beta:
			return alpha
	var best := -4
	for c: int in BY_RANK:
		if hl & (1 << c) == 0:
			continue
		var v := after_lead(hl, hf, pl, pf, tl, tf, ql, qf, cl, c, alpha, beta, m)
		if v > best:
			best = v
			if v > alpha:
				alpha = v
				if alpha >= beta:
					break
	return best


## The leader leads c (with the marriage if it holds the partner). Value for the leader.
func after_lead(hl: int, hf: int, pl: int, pf: int, tl: int, tf: int, ql: int, qf: int, cl: int, c: int, alpha: int, beta: int, m: int = 0) -> int:
	var r5 := c % 5
	if r5 == 1 or r5 == 2:
		var partner := c + 1 if r5 == 1 else c - 1
		if hl & (1 << partner) != 0:
			ql += 40 if c / 5 == trump else 20
			if tl > 0 and pl + ql >= 66:
				return _gp(cl, pf + (qf if tf > 0 else 0), tf)
	var rest := hl & ~(1 << c)
	var legal := replies(hf, c)
	var worst := 4
	for r in 20:
		if legal & (1 << r) == 0:
			continue
		var v := trick(rest, hf & ~(1 << r), pl, pf, tl, tf, ql, qf, cl, c, r, alpha, beta, m)
		if v < worst:
			worst = v
			if v < beta:
				beta = v
				if alpha >= beta:
					break
	return worst


## The trick c (led) and r (reply) is played; hands are already without them. Value for the leader.
func trick(hl: int, hf: int, pl: int, pf: int, tl: int, tf: int, ql: int, qf: int, cl: int, c: int, r: int, alpha: int, beta: int, m: int = 0) -> int:
	var pts: int = P[c % 5] + P[r % 5]
	var follower_wins := (r > c) if r / 5 == c / 5 else (r / 5 == trump)
	if not follower_wins:
		pl += pts
		tl += 1
		if pl + ql >= 66 and (hl != 0 or m & 1 == 0):
			return _gp(cl, pf + (qf if tf > 0 else 0), tf)
		if hl == 0:
			if cl == 0:
				return 1
			var pen1 := 3 if snap_tricks == 0 else 2
			return -pen1 if cl == 1 else pen1
		return lead(hl, hf, pl, pf, tl, tf, ql, qf, cl, alpha, beta, m)
	pf += pts
	tf += 1
	var fcl := (3 - cl) % 3
	if pf + qf >= 66 and (hl != 0 or m & 2 == 0):
		return -_gp(fcl, pl + (ql if tl > 0 else 0), tl)
	if hl == 0:
		if cl == 0:
			return -1
		var pen2 := 3 if snap_tricks == 0 else 2
		return pen2 if cl == 1 else -pen2
	return -lead(hf, hl, pf, pl, tf, tl, qf, ql, fcl, -beta, -alpha, ((m & 1) << 1) | (m >> 1))


## I am on lead. Returns {card: value for me}. m: bit 0 = I must call 66 myself, bit 1 = the other side must. With narrow = true only the best card has its value
## (every card that is not better than an earlier one gets -9), which is cheaper.
func root_lead(me: int, opp: int, p_me: int, p_opp: int, t_me: int, t_opp: int, q_me: int, q_opp: int, cl: int, narrow: bool, m: int = 0) -> Dictionary:
	var out := {}
	var alpha := -4
	for c in range(19, -1, -1):
		if me & (1 << c) == 0:
			continue
		var v := after_lead(me, opp, p_me, p_opp, t_me, t_opp, q_me, q_opp, cl, c, alpha, 4, m)
		if not narrow:
			out[c] = v
		elif v > alpha:  # a value at or under the bound only says "not better"
			out[c] = v
			alpha = v
		else:
			out[c] = -9
	return out


## The other side led `c` (already out of `opp`, its marriage already in q_opp). Returns {card: value
## for me}. cl as seen from ME: 0 nobody, 1 I closed, 2 the leader closed.
func root_follow(me: int, opp: int, p_me: int, p_opp: int, t_me: int, t_opp: int, q_me: int, q_opp: int, cl: int, c: int, narrow: bool, m: int = 0) -> Dictionary:
	var out := {}
	var legal := replies(me, c)
	var lcl := (3 - cl) % 3
	var beta := 4
	for r in 20:
		if legal & (1 << r) == 0:
			continue
		var v := trick(opp, me & ~(1 << r), p_opp, p_me, t_opp, t_me, q_opp, q_me, lcl, c, r, -4, beta, ((m & 1) << 1) | (m >> 1))
		if not narrow:
			out[r] = -v
		elif v < beta:
			out[r] = -v
			beta = v
		else:
			out[r] = -9
	return out
