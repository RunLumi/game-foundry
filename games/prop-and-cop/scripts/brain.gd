extends RefCounted
## How a player who sees only his own cards bids and plays. look() copies what one seat can know; everything else
## works on that copy alone, so nobody here can peek. It deals the unseen cards at random many times, in ways that
## fit what has happened, plays each deal out with simple manners, and keeps what worked most often.
## Work is done in small steps (step()), so the screen never stops. Cards are bits 0 to 51 of one number.

const Hand = preload("res://scripts/hand.gd")

const SUIT := 0x1FFF
const ALL := (1 << 52) - 1
## Deals tried for each way of playing.
const TRIES := {"easy": 5, "steady": 16, "sharp": 40}
const HINT_TRIES := 60
## How sure a player wants to be of a solo before he says it. CARE is what the other bids need on top: an imagined
## deal is kinder than the table, above all when the hand is laid open (measured with tools/measure.gd).
const NERVE := {"winnie": 0.60, "arthur": 0.52, "ted": 0.44}
const CARE := {Hand.PROP: 0.0, Hand.COP: 0.0, Hand.SOLO: 0.0, Hand.MISERE: 0.26, Hand.ABUNDANCE: 0.10, Hand.ROYAL: 0.10, Hand.OPEN: 0.50, Hand.DECLARED: 0.36}

var view: Dictionary = {}
var moves: Array = []  # what is being compared: cards, bids or suits
var good: Array = []  # how often each one worked
var tried := 0  # deals played out for each one
var goal := 16
var _rng := RandomNumberGenerator.new()
static var _top := PackedInt32Array()  # for each of the 8192 sets of a suit, its highest card

# One deal that is being played out.
var _h := PackedInt64Array([0, 0, 0, 0])
var _trumps := -1
var _a := 0  # bit set of the seats of the side that bid
var _miss := false  # somebody wants no trick at all
var _gone := 0  # cards that have been played


## Everything a seat can know: its own cards, what was said and played, the turned card, and an open misère.
static func look(h, seat: int) -> Dictionary:
	var out := {"seat": seat, "mine": h.hand(seat), "dealer": h.dealer, "turned": h.turned, "bids": h.bids.duplicate(true), "phase": h.phase,
		"contract": h.contract, "declarer": h.declarer, "partner": h.partner, "trumps": h.trumps, "plays": h.plays.duplicate(true),
		"options": h.options(seat), "legal": h.legal(seat), "shown": {}}
	for s in 4:
		if s != seat and h.is_shown(s):
			out["shown"][s] = h.hand(s)
	return out


static func _bits(cards: Array) -> int:
	var b := 0
	for c in cards:
		b |= 1 << c
	return b


static func _make_tables() -> void:
	if not _top.is_empty():
		return
	_top.resize(8192)
	_top[0] = -1
	for m in range(1, 8192):
		_top[m] = 12 if m >= 4096 else _top[m >> 1] + 1


## Highest and lowest card of a set within suit s, as a card number; -1 when there is none.
static func _hi(set_: int, s: int) -> int:
	var t := _top[(set_ >> (13 * s)) & SUIT]
	return -1 if t < 0 else 13 * s + t


static func _lo(set_: int, s: int) -> int:
	var m := (set_ >> (13 * s)) & SUIT
	return -1 if m == 0 else 13 * s + _top[m & -m]


## Prepares the question for this seat: which card, which bid or which trumps.
func begin(v: Dictionary, tries: int, seed_: int) -> void:
	_make_tables()
	view = v
	goal = tries
	tried = 0
	_rng.seed = seed_
	if v["phase"] == "play":
		moves = _sensible(_different(v["legal"]))
	elif v["phase"] == "suit":
		moves = [0, 1, 2, 3]
	else:
		moves = v["options"].filter(func(b: int) -> bool: return b != Hand.PASS and _worth_a_thought(b))
	good = []
	good.resize(moves.size())
	good.fill(0.0)
	if v["phase"] == "play" and moves.size() == 1:
		tried = goal


func is_done() -> bool:
	return tried >= goal or moves.is_empty()


## Of cards that are as good as each other (nothing unseen lies between them) only the lowest is tried.
func _different(legal: Array) -> Array:
	var out: Array = []
	var gone := _bits(view["plays"].map(func(p: Array) -> int: return p[1]))
	var on: Array = view["plays"].slice(view["plays"].size() - view["plays"].size() % 4)
	for p in on:
		gone &= ~(1 << p[1])  # a card on the table still counts
	var last := -9
	for c in legal:
		var same: bool = last >= 0 and c / 13 == last / 13
		if same:
			for between in range(last + 1, c):
				same = same and gone & (1 << between) != 0
		if not same:
			out.append(c)
		last = c
	return out


## Leaves out what nobody at a card table does. Of cards that do not take the trick only the lowest of each suit is
## left, of the last player's cards that take it only the lowest of each suit, and the last player never takes a
## trick that his own side has already. In a misère everything else is the point, so nothing is left out.
func _sensible(cards: Array) -> Array:
	var on: Array = view["plays"].slice(view["plays"].size() - view["plays"].size() % 4)
	if on.is_empty() or view["contract"] in [Hand.MISERE, Hand.OPEN]:
		return cards
	var best := Hand.winner_of(on, view["trumps"])
	var taking := cards.filter(func(c: int) -> bool: return Hand.beats(c, best[1], view["trumps"]))
	var giving := _lowest_of_each(cards.filter(func(c: int) -> bool: return not c in taking))
	if on.size() == 3:
		taking = _lowest_of_each(taking)
		if not giving.is_empty() and _with_me(best[0]):
			return giving
	return taking + giving


static func _lowest_of_each(cards: Array) -> Array:
	return cards.filter(func(c: int) -> bool: return not cards.any(func(x: int) -> bool: return x / 13 == c / 13 and x < c))


func _with_me(seat: int) -> bool:
	return (seat in [view["declarer"], view["partner"]]) == (view["seat"] in [view["declarer"], view["partner"]])


## What good manners say about a card when the imagined deals do not tell it from another: less is better.
func _cost(c: int) -> float:
	var on: Array = view["plays"].slice(view["plays"].size() - view["plays"].size() % 4)
	var rank := c % 13
	var trumps: int = view["trumps"]
	var extra := 20.0 if c / 13 == trumps else 0.0
	var mine: bool = view["seat"] in [view["declarer"], view["partner"]]
	if view["contract"] in [Hand.MISERE, Hand.OPEN]:
		if on.is_empty():
			return rank
		var w := Hand.winner_of(on, trumps)
		var takes := Hand.beats(c, w[1], trumps)
		if mine:
			return 30.0 - rank if takes else -float(rank)
		if w[0] == view["declarer"]:
			return 30.0 if takes else -float(rank)  # he has it: stay under him, as high as can be
		return -float(rank) if on.any(func(p: Array) -> bool: return p[0] == view["declarer"]) else float(rank)
	if on.is_empty():
		return rank + extra
	var best := Hand.winner_of(on, trumps)
	if not Hand.beats(c, best[1], trumps):
		return rank + extra
	return 15.0 + rank + extra if _with_me(best[0]) else rank * 0.5 - 8.0 + extra * 0.2


## Bids that cannot be right are not worth playing out.
func _worth_a_thought(b: int) -> bool:
	var mine: Array = view["mine"]
	var count := [0, 0, 0, 0]
	var high := 0
	for c in mine:
		count[c / 13] += 1
		high += 1 if c % 13 >= 10 else 0
	match b:
		Hand.ABUNDANCE:
			return count.max() >= 5 and high >= 4
		Hand.ROYAL:
			return count[view["turned"] / 13] >= 5 and high >= 4
		Hand.DECLARED:
			return high >= 8
		Hand.OPEN, Hand.MISERE:
			return high <= 4
	return true


## Plays one more random deal for every move. Call it until is_done().
func step() -> void:
	if is_done():
		return
	if view["phase"] == "play":
		_step_play()
	else:
		_step_bid()
	tried += 1


## [move, how often it worked, 0 to 1]. For a bid the best one that the nerve allows, or pass.
func best(nerve: float = 0.55, exact: bool = false) -> Array:
	if view["phase"] == "bid":
		return _best_bid(nerve)
	var most: float = range(moves.size()).map(share).max()
	# A few imagined deals cannot tell cards apart that lie close together. The hint (`exact`) takes only real equals.
	var close := 0.0001 if exact else clampf(1.6 / goal, 0.05, 0.1)
	var at := -1
	for i in moves.size():
		if share(i) >= most - close and (at < 0 or _prefers(i, at)):
			at = i
	return [moves[at], share(at)]


func _prefers(i: int, j: int) -> bool:
	return good[i] > good[j] if view["phase"] == "suit" else _cost(moves[i]) < _cost(moves[j])


## True when the imagined deals made no difference between the cards at all.
func is_all_one() -> bool:
	return moves.size() < 2 or range(moves.size()).map(share).min() == range(moves.size()).map(share).max()


## How often a move worked, without the small change that only decides between equals.
func share(i: int) -> float:
	return 0.0 if tried == 0 else clampf(floorf(good[i] + 0.001) / tried, 0.0, 1.0)


func _best_bid(nerve: float) -> Array:
	var out := [Hand.PASS, 0.0]
	var most := 0.0
	for i in moves.size():
		var p := share(i)
		var b: int = moves[i]
		var others: int = 1 if b in [Hand.PROP, Hand.COP] else 3
		var needs := minf(nerve + CARE[b], 0.97)
		var gain: float = (2.0 * p - 1.0) * Hand.WORTH[b] * others
		if p >= needs and gain > most:
			most = gain
			out = [b, p]
	return out


# ── what the others may hold ────────────────────────────────────────────────
## Deals the unseen cards to the other three in a way that fits what has been seen.
func _imagine() -> void:
	var me: int = view["seat"]
	var mine := _bits(view["mine"])
	var held := [13, 13, 13, 13]
	var lacks := [0, 0, 0, 0]  # bit sets of suits that a seat has run out of
	var gone := 0
	var lead := -1
	var plays: Array = view["plays"]
	for i in plays.size():
		var s: int = plays[i][0]
		var c: int = plays[i][1]
		if i % 4 == 0:
			lead = c / 13
		elif c / 13 != lead:
			lacks[s] |= 1 << lead
		held[s] -= 1
		gone |= 1 << c
	for s in 4:
		_h[s] = 0
	_h[me] = mine
	var pool: Array = []
	var fixed := mine | gone
	for s in view["shown"]:
		_h[s] = _bits(view["shown"][s])
		fixed |= _h[s]
		held[s] = 0
	var d: int = view["dealer"]
	if d != me and fixed & (1 << view["turned"]) == 0:
		_h[d] |= 1 << view["turned"]
		fixed |= 1 << view["turned"]
		held[d] -= 1
	held[me] = 0
	for c in 52:
		if fixed & (1 << c) == 0:
			pool.append(c)
	_gone = gone
	for attempt in 12:
		if _hand_out(pool, held, lacks, attempt == 11):
			return


func _hand_out(pool: Array, held: Array, lacks: Array, force: bool) -> bool:
	var cards := pool.duplicate()
	for i in range(cards.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var c: int = cards[i]
		cards[i] = cards[j]
		cards[j] = c
	# The cards that fit in the fewest hands go first.
	if lacks.max() > 0:
		cards.sort_custom(func(a: int, b: int) -> bool: return _fits(a, held, lacks) < _fits(b, held, lacks))
	var room := held.duplicate()
	var got := [0, 0, 0, 0]
	for c in cards:
		var choices := 0
		for s in 4:
			if room[s] > 0 and lacks[s] & (1 << (c / 13)) == 0:
				choices += room[s]
		if choices == 0:
			if not force:
				return false
			for s in 4:
				if room[s] > 0:
					got[s] |= 1 << c
					room[s] -= 1
					break
			continue
		var at := _rng.randi_range(1, choices)
		for s in 4:
			if room[s] > 0 and lacks[s] & (1 << (c / 13)) == 0:
				at -= room[s]
				if at <= 0:
					got[s] |= 1 << c
					room[s] -= 1
					break
	for s in 4:
		_h[s] |= got[s]
	return true


static func _fits(c: int, held: Array, lacks: Array) -> int:
	var n := 0
	for s in 4:
		n += 1 if held[s] > 0 and lacks[s] & (1 << (c / 13)) == 0 else 0
	return n * 100 + c


## How well a hand suits what its owner has said: many high cards and trumps, or few high cards.
static func _suits_bid(set_: int, bid: int, trumps: int) -> int:
	var n := 0
	for s in 4:
		var m := (set_ >> (13 * s)) & SUIT
		for r in range(13):
			if m & (1 << r) != 0:
				if bid in [Hand.MISERE, Hand.OPEN]:
					n -= r
				else:
					n += maxi(0, r - 8) + (4 if s == trumps else 0)
	return n


## Of three imagined deals the one in which the bidder's hand fits his bid best.
func _imagine_bidder(who: int, bid: int, trumps: int, times: int = 3) -> void:
	if who == view["seat"] or who < 0 or view["shown"].has(who):
		_imagine()
		return
	var kept := PackedInt64Array()
	var most := -99999
	for _k in times:
		_imagine()
		var n := _suits_bid(_h[who], bid, trumps)
		if n > most:
			most = n
			kept = _h.duplicate()
	_h = kept


# ── trying moves ────────────────────────────────────────────────────────────
func _step_play() -> void:
	_trumps = view["trumps"]
	_a = 1 << view["declarer"] | (1 << view["partner"] if view["partner"] >= 0 else 0)
	_miss = view["contract"] in [Hand.MISERE, Hand.OPEN]
	_imagine_bidder(view["declarer"], view["contract"], _trumps)
	var base := _h.duplicate()
	var gone := _gone
	var on: Array = view["plays"].slice(view["plays"].size() - view["plays"].size() % 4)
	var made := 0
	for i in range(0, view["plays"].size() - 3, 4):
		if _a & (1 << Hand.winner_of(view["plays"].slice(i, i + 4), _trumps)[0]):
			made += 1
	var bid_side: bool = _a & (1 << view["seat"]) != 0
	for i in moves.size():
		_h = base.duplicate()
		_gone = gone
		var n := _finish(on, view["seat"], moves[i], made)
		var won: bool = n == 0 if _miss else n >= Hand.NEEDS[view["contract"]]
		# A whole point for the contract, and a little for tricks, which decides between moves that are equal.
		good[i] += (1.0 if won == bid_side else 0.0) + 0.0001 * (n if bid_side != _miss else 13 - n) / 13.0 / goal


func _step_bid() -> void:
	var me: int = view["seat"]
	var eldest: int = (view["dealer"] + 1) % 4
	var who := -1
	for b in view["bids"]:
		if b[1] == Hand.PROP:
			who = b[0]
	_imagine_bidder(who, Hand.PROP, view["turned"] / 13, 2)
	var base := _h.duplicate()
	for i in moves.size():
		_h = base.duplicate()
		_gone = 0
		var bid: int = Hand.ABUNDANCE if view["phase"] == "suit" else moves[i]
		_a = 1 << me
		_miss = bid in [Hand.MISERE, Hand.OPEN]
		_trumps = view["turned"] / 13 if bid in [Hand.PROP, Hand.COP, Hand.SOLO, Hand.ROYAL] else -1
		if view["phase"] == "suit":
			_trumps = moves[i]
		elif bid == Hand.ABUNDANCE:
			_trumps = best_suit(view["mine"])
		if bid == Hand.COP:
			_a |= 1 << who
		elif bid == Hand.PROP:
			# Whoever accepts is likely to be the strongest of the others.
			var mate := (me + 1) % 4
			for s in 4:
				if s != me and _suits_bid(_h[s], bid, _trumps) > _suits_bid(_h[mate], bid, _trumps):
					mate = s
			_a |= 1 << mate
		var n := _finish([], me if bid == Hand.DECLARED else eldest, -1, 0)
		good[i] += (1.0 if (n == 0 if _miss else n >= Hand.NEEDS[bid]) else 0.0) + 0.0001 * n / 13.0 / goal


## The suit with the most cards, high ones counting more.
static func best_suit(mine: Array) -> int:
	var n := [0.0, 0.0, 0.0, 0.0]
	for c in mine:
		n[c / 13] += 2.0 + maxf(0.0, c % 13 - 8) * 0.5
	return n.find(n.max())


## Plays the deal in _h out from here. `on` is what lies on the table, `seat` plays next, `first` is the card it
## tries (-1: its own choice). Returns the tricks of the side that bid.
func _finish(on: Array, seat: int, first: int, made: int) -> int:
	var led := -1
	var best_card := -1
	var best_seat := -1
	var n := on.size()
	for p in on:
		if led < 0:
			led = p[1] / 13
			best_card = p[1]
			best_seat = p[0]
		elif Hand.beats(p[1], best_card, _trumps):
			best_card = p[1]
			best_seat = p[0]
	while _h[seat] != 0 or n > 0:
		var c := first if first >= 0 else _manners(seat, n, led, best_card, best_seat)
		first = -1
		_h[seat] &= ~(1 << c)
		_gone |= 1 << c
		if n == 0:
			led = c / 13
			best_card = c
			best_seat = seat
		elif (c > best_card) if c / 13 == best_card / 13 else c / 13 == _trumps:
			best_card = c
			best_seat = seat
		n += 1
		seat = (seat + 1) % 4
		if n == 4:
			n = 0
			seat = best_seat
			if _a & (1 << best_seat):
				made += 1
				if _miss:
					return made
	return made


# ── manners: how everybody plays in an imagined deal ────────────────────────
func _manners(seat: int, n: int, led: int, best_card: int, best_seat: int) -> int:
	if _miss:
		return _dodge(seat) if n == 0 else _under(seat, led, best_card, best_seat)
	return _lead(seat) if n == 0 else _follow(seat, n, led, best_card, best_seat)


func _lead(seat: int) -> int:
	var h := _h[seat]
	var bids: bool = _a & (1 << seat) != 0
	var unseen := ALL & ~_gone & ~h
	# The side that bid draws trumps while it is strong in them.
	if bids and _trumps >= 0:
		var t := (h >> (13 * _trumps)) & SUIT
		var out := (unseen >> (13 * _trumps)) & SUIT
		if t != 0 and out != 0 and _top[t] > _top[out]:
			return 13 * _trumps + _top[t]
	var pick := -1
	var long := -1
	for s in 4:
		var m := (h >> (13 * s)) & SUIT
		if m == 0 or s == _trumps:
			continue
		if _top[m] > _top[(unseen >> (13 * s)) & SUIT]:
			return 13 * s + _top[m]  # nobody holds a higher one
		var size := _count(m)
		if size > long:
			long = size
			pick = 13 * s + _top[m & -m]
	return pick if pick >= 0 else _lo(h, _trumps)


func _follow(seat: int, n: int, led: int, best_card: int, best_seat: int) -> int:
	var h := _h[seat]
	var with_me: bool = (_a & (1 << best_seat) != 0) == (_a & (1 << seat) != 0)
	var m := (h >> (13 * led)) & SUIT
	if m != 0:
		var low := 13 * led + _top[m & -m]
		if best_card / 13 != led or with_me and (n == 3 or best_card % 13 >= 10):
			return low  # trumped already, or ours already
		var above := m & ~((2 << (best_card % 13)) - 1)
		if above == 0:
			return low
		if n == 3:
			return 13 * led + _top[above & -above]
		var out := ((ALL & ~_gone & ~h) >> (13 * led)) & SUIT
		if _top[m] > _top[out]:
			return 13 * led + _top[m]
		return low if n == 1 or with_me else 13 * led + _top[m]
	if _trumps >= 0 and not (with_me and (n == 3 or best_card % 13 >= 11)):
		var t := (h >> (13 * _trumps)) & SUIT
		if best_card / 13 == _trumps:
			t &= ~((2 << (best_card % 13)) - 1)
		if t != 0:
			return 13 * _trumps + _top[t & -t]
	return _throw(h)


## Nothing to win: the lowest card outside trumps, from the shortest suit.
func _throw(h: int) -> int:
	var pick := -1
	var least := 99
	for s in 4:
		var m := (h >> (13 * s)) & SUIT
		if m == 0 or s == _trumps:
			continue
		var low := _top[m & -m]
		var n := low * 2 + _count(m)
		if n < least:
			least = n
			pick = 13 * s + low
	return pick if pick >= 0 else _lo(h, _trumps)


## Leading in a misère: everybody leads low.
func _dodge(seat: int) -> int:
	var h := _h[seat]
	var pick := -1
	var least := 99
	for s in 4:
		var m := (h >> (13 * s)) & SUIT
		if m != 0 and _top[m & -m] < least:
			least = _top[m & -m]
			pick = 13 * s + least
	return pick


## Following in a misère: the highest card that stays under; who must win, wins high; who is out, throws his worst.
func _under(seat: int, led: int, best_card: int, best_seat: int) -> int:
	var h := _h[seat]
	var bids: bool = _a & (1 << seat) != 0
	var m := (h >> (13 * led)) & SUIT
	if m != 0:
		var below := m & ((1 << (best_card % 13)) - 1)
		if bids:
			return 13 * led + (_top[below] if below != 0 else _top[m])
		if _a & (1 << best_seat):
			return 13 * led + (_top[below] if below != 0 else _top[m])  # he has it: let him keep it
		return 13 * led + _top[m]
	var pick := -1
	var most := -1
	for s in 4:
		var k := (h >> (13 * s)) & SUIT
		if k != 0 and _top[k] > most:
			most = _top[k]
			pick = 13 * s + most
	return pick


static func _count(m: int) -> int:
	var n := 0
	while m != 0:
		m &= m - 1
		n += 1
	return n
