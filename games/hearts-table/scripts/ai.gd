extends RefCounted
## Hearts Table computer players: passing and card play from what a seated player
## can see (own hand, cards played, points taken, who showed out of a suit). Every choice
## comes with a reason code (hand_log.gd has the words), which the Hint uses too. Pure.
##
## Context dictionary for play: hand, seat, trick (cards in play order), leader,
## first (first trick of the hand), broken, seen (every card played this hand,
## current trick too), voids (Array of 4 Arrays of suits each seat has shown out of),
## won (point cards each seat has taken).

const R = preload("res://scripts/rules.gd")

## A seat with every point so far, and at least this many, may be shooting the moon: the
## others then keep points back and take a few on purpose. Chosen by simulation (DESIGN.md).
const GUARD_FROM := 6
## A lead up to the ten counts as low; above it the reason says only that it is the least risky.
const LOW_LEAD := 8
const KING_SPADES := R.SPADE * 13 + 11
const ACE_SPADES := R.SPADE * 13 + 12


# ── passing ─────────────────────────────────────────────────────────────────
## How badly a card wants to leave the hand: high spades around the queen, high
## hearts, and high cards in short suits come first.
static func danger(c: int, hand: Array) -> float:
	var s := R.suit(c)
	var r := R.rank(c)
	var n := R.count_suit(hand, s)
	if s == R.SPADE:
		if n >= 5:
			return float(r)  # a long spade suit protects the queen
		if c == R.QUEEN_SPADES:
			return 100.0
		if r >= 11:
			return 90.0 + r
		return float(r)
	if s == R.HEART:
		return 40.0 + r * 2.0
	var short := 12.0 if n <= 2 else 0.0
	return r * 2.5 + short


static func choose_pass(hand: Array) -> Array:
	var ranked := hand.duplicate()
	ranked.sort_custom(func(a: int, b: int) -> bool: return danger(a, hand) > danger(b, hand))
	return ranked.slice(0, R.PASS_COUNT)


# ── play ────────────────────────────────────────────────────────────────────
static func lowest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) < R.rank(best):
			best = c
	return best


static func highest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) > R.rank(best):
			best = c
	return best


static func _pick(card: int, code: String) -> Dictionary:
	return {"card": card, "code": code}


## {card, code} for the seat to play.
static func choose(ctx: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var trick: Array = ctx["trick"]
	var legal: Array = R.legal(hand, trick, ctx["broken"], ctx["first"])
	if legal.size() == 1:
		return _pick(legal[0], "only")
	if trick.is_empty():
		return _lead(ctx, legal)
	if R.count_suit(hand, R.suit(trick[0])) > 0:
		return _follow(ctx, legal)
	return _discard(ctx, legal)


## The other seat that has every point so far and at least GUARD_FROM of them, or -1.
static func shooter(ctx: Dictionary) -> int:
	var holder := -1
	for s in 4:
		if R.trick_points(ctx["won"][s]) > 0:
			if holder >= 0:
				return -1
			holder = s
	if holder < 0 or holder == ctx["seat"] or R.trick_points(ctx["won"][holder]) < GUARD_FROM:
		return -1
	return holder


static func _queen_out(ctx: Dictionary) -> bool:
	return not R.QUEEN_SPADES in ctx["seen"] and not R.QUEEN_SPADES in ctx["hand"]


static func _lead(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var guard: bool = R.QUEEN_SPADES in hand or KING_SPADES in hand or ACE_SPADES in hand
	# Flush out the queen with a spade that cannot catch her.
	if _queen_out(ctx) and not guard:
		var low_spades: Array = legal.filter(func(c: int) -> bool: return R.suit(c) == R.SPADE)
		if not low_spades.is_empty():
			return _pick(highest(low_spades), "flush")
	# Otherwise lead low from a suit that is not spades when the high spades are yours.
	var pool: Array = legal.filter(func(c: int) -> bool:
		return not (guard and R.suit(c) == R.SPADE) and R.suit(c) != R.HEART)
	if pool.is_empty():  # never lead the queen of spades while another card can go
		pool = legal.filter(func(c: int) -> bool: return c != R.QUEEN_SPADES)
	var c := lowest(pool)
	return _pick(c, "low" if R.rank(c) <= LOW_LEAD else "least")


static func _follow(ctx: Dictionary, legal: Array) -> Dictionary:
	var trick: Array = ctx["trick"]
	var led := R.suit(trick[0])
	var at := R.winning_index(trick)
	var win: int = trick[at]
	var last: bool = trick.size() == 3
	var pts := R.trick_points(trick)
	var safe: Array = legal.filter(func(c: int) -> bool: return c != R.QUEEN_SPADES)
	# A few points taken now cost less than 26 later.
	var moon := shooter(ctx)
	if moon >= 0 and last and pts > 0 and pts < 13 and R.seat_of(ctx["leader"], at) == moon:
		var takers: Array = safe.filter(func(c: int) -> bool: return R.beats(c, win, led))
		if not takers.is_empty():
			return _pick(highest(takers), "stop")
	var under: Array = safe.filter(func(c: int) -> bool: return not R.beats(c, win, led))
	if R.QUEEN_SPADES in legal and led == R.SPADE and R.rank(win) > R.rank(R.QUEEN_SPADES):
		if moon >= 0 and R.seat_of(ctx["leader"], at) == moon:
			return _pick(highest(under if not under.is_empty() else safe), "keep")
		return _pick(R.QUEEN_SPADES, "drop")
	if last and pts == 0:
		return _pick(highest(safe), "free")
	if not under.is_empty():
		return _pick(highest(under), "under")
	return _pick(highest(safe), "must") if last else _pick(lowest(safe), "cheap")


static func _discard(ctx: Dictionary, legal: Array) -> Dictionary:
	var moon := shooter(ctx)
	var points: Array = legal.filter(func(c: int) -> bool: return R.points_of(c) > 0)
	if moon >= 0 and not points.is_empty():
		var trick: Array = ctx["trick"]
		var played := false
		for i in trick.size():
			played = played or R.seat_of(ctx["leader"], i) == moon
		if played and R.seat_of(ctx["leader"], R.winning_index(trick)) != moon:
			return _pick(R.QUEEN_SPADES if R.QUEEN_SPADES in points else highest(points), "give")
		var plain: Array = legal.filter(func(c: int) -> bool: return R.points_of(c) == 0)
		if not plain.is_empty():
			return _pick(_spare(ctx["hand"], plain), "keep")
	if R.QUEEN_SPADES in legal:
		return _pick(R.QUEEN_SPADES, "queen")
	if _queen_out(ctx):
		for c in [ACE_SPADES, KING_SPADES]:
			if c in legal:
				return _pick(c, "shed")
	if not points.is_empty():
		return _pick(highest(points), "heart")
	return _pick(_spare(ctx["hand"], legal), "spare")


## The highest card of the shortest suit, more or less, to make a void.
static func _spare(hand: Array, cards: Array) -> int:
	var best: int = cards[0]
	var best_score := -1.0
	for c in cards:
		var score := R.rank(c) * 2.0 + (13 - R.count_suit(hand, R.suit(c)))
		if score > best_score:
			best_score = score
			best = c
	return best
