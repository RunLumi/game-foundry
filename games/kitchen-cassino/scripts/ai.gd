## The computer player. It is handed a SeatView, which holds only what its seat has seen, and every
## move it makes comes from the same Rules.legal_actions() a person's move is checked against.
##
## Level 0, easy: usually the richest take in front of it, now and then whichever comes to hand; else it
##   lays down its least valuable card, or just any card. It does not look at what it leaves behind.
## Level 1, steady: weighs what a move takes now against what the other side could take from the
##   table it leaves, from the odds on the cards not yet seen.
## Level 2, sharp: picks the moves level 1 likes, deals the unseen cards to the other side in many
##   possible ways, plays each one to the end of the deal and counts what each move is worth. In the
##   last deal there is only one possible hand, and it searches the order of play.
##
## The same view and rng_seed give the same move: nothing here reads a clock or keeps anything
## between calls, so it is also safe to call from a thread.
##
## Level 2's time for one move, measured on a desktop (Intel Core i5-13420H, Godot 4.7.2 headless,
## one thread) over 1,152 moves of 24 whole hands: mean 13 ms, median 14 ms, 99 in 100 under 45 ms,
## longest 98 ms. Not measured on a phone; one five times slower would still stay under half a second.
## See the "## API" block in rules.gd and docs/ENGINE-NOTES.md.
class_name AI
extends RefCounted

const _Rules := preload("rules.gd")

## How much of the other side's expected take counts against a move (level 1).
const _FEAR := 0.9
## How much a build of one's own that is likely to come back counts (level 1).
const _HOPE := 0.7
## Level 2: how many moves it looks into, and how many playouts it shares between them.
const _CANDIDATES := 10
const _PLAYOUTS := 240
const _FEWEST_WORLDS := 24
const _MOST_WORLDS := 100
## In the playouts, once neither side holds more than this many cards every order of them is tried.
const _SEARCH_FROM := 1
## How much level 1's opinion still counts at level 2.
const _PRIOR := 0.15


static func choose(view: Dictionary, level: int, rng_seed: int) -> Dictionary:
	if view.is_empty() or view["over"] or view["turn"] != view["seat"]:
		return {}
	var position := _position(view)
	var actions: Array = _Rules.legal_actions(position)
	if actions.is_empty():
		return {}
	if actions.size() == 1:
		return actions[0]
	var rng := RandomNumberGenerator.new()
	var mixed := rng_seed
	for c in view["hand"]:
		mixed = mixed * 1000003 + int(c) + 1
	for c in view["table"]:
		mixed = mixed * 1000003 + int(c) + 1
	rng.seed = mixed
	if level <= 0:
		return _easy(actions, rng)
	var odds := _Odds.new(view)
	var opinions: Array = []
	for action in actions:
		opinions.append(_appraise(view, odds, action) + rng.randf() * 0.001)
	if level == 1:
		var best := 0
		for i in actions.size():
			if opinions[i] > opinions[best]:
				best = i
		return actions[best]
	return actions[_search(view, odds, actions, opinions, rng)]


## The parts of a state that the rules need to list one's own moves.
static func _position(view: Dictionary) -> Dictionary:
	var hands: Array = [[], []]
	hands[view["seat"]] = view["hand"]
	return {"turn": view["seat"], "hands": hands, "table": view["table"], "builds": view["builds"], "over": false}


static func _easy(actions: Array, rng: RandomNumberGenerator) -> Dictionary:
	var takes: Array = actions.filter(func(a: Dictionary) -> bool: return a["type"] == "capture")
	var trails: Array = actions.filter(func(a: Dictionary) -> bool: return a["type"] == "trail")
	if not takes.is_empty():
		# Usually the richest take in front of it; now and then whichever comes to hand.
		if rng.randf() < 0.25:
			return takes[rng.randi() % takes.size()]
		var best: Dictionary = takes[0]
		var most := -1.0
		for take in takes:
			var gain: float = _Cards.worth(take["card"]) + 0.3 * take["builds"].size()
			for c: int in take["loose"]:
				gain += _Cards.worth(c)
			if gain > most:
				most = gain
				best = take
		return best
	if not trails.is_empty():
		if rng.randf() < 0.4:
			return trails[rng.randi() % trails.size()]
		var spare: Dictionary = trails[0]
		for trail in trails:
			if _Cards.worth(trail["card"]) < _Cards.worth(spare["card"]):
				spare = trail
		return spare
	return actions[rng.randi() % actions.size()]


# ---- what a card is worth and what can be taken ------------------------------------------------------

class _Cards:
	## Points a card scores by itself once taken.
	static func points(c: int) -> float:
		if c == 22:
			return 2.0
		if c == 40 or c % 13 == 0:
			return 1.0
		return 0.0


	## The same, plus its share of "most cards" and "most spades".
	static func worth(c: int) -> float:
		return points(c) + (0.22 if c >= 39 else 0.12)


	## The loose number cards one card of value v would take: every v, then groups that add to v, each
	## started from the largest card still free. Quick, and nearly always the largest take there is.
	static func takeable(v: int, table: Array) -> Array:
		var got: Array = []
		var small: Array = []  # below v, largest value first
		for c: int in table:
			var x := c % 13 + 1
			if x == v:
				got.append(c)
			elif x < v:
				var at := small.size()
				while at > 0 and small[at - 1] % 13 < c % 13:
					at -= 1
				small.insert(at, c)
		if small.size() < 2:
			return got
		var taken := 0
		for i in small.size():
			if taken & (1 << i):
				continue
			taken |= fill(small, i + 1, v - (small[i] % 13 + 1), taken, 1 << i)
		for i in small.size():
			if taken & (1 << i):
				got.append(small[i])
		return got


	## A mask of one more group of exactly `need` from the cards still free, or 0.
	static func fill(small: Array, from: int, need: int, taken: int, mask: int) -> int:
		if need == 0:
			return mask
		for i in range(from, small.size()):
			var x: int = small[i] % 13 + 1
			if x <= need and not taken & (1 << i):
				var found := fill(small, i + 1, need - x, taken, mask | (1 << i))
				if found != 0:
					return found
		return 0


	## What the other side can be expected to take from this table. `builds` are [value, worth, cards].
	static func threat(table: Array, builds: Array, chance: PackedFloat64Array, sure: int, sweeps: bool) -> float:
		if table.is_empty() and builds.is_empty():
			return 0.0
		var takes: Array = []  # [gain, chance]
		for v in range(1, 11):
			var p := 1.0 if sure & (1 << v) else chance[v]
			if p <= 0.0:
				continue
			var loose := takeable(v, table)
			var gain := 0.0
			var clears := loose.size() == table.size()
			var found := not loose.is_empty()
			for c: int in loose:
				gain += worth(c)
			for build in builds:
				if build[0] == v:
					gain += build[1]
					found = true
				else:
					clears = false
			if found:
				takes.append([gain + 0.15 + (1.0 if clears and sweeps else 0.0), p])
		for c: int in table:
			if c % 13 >= 10 and chance[c % 13 + 1] > 0.0:
				var empties := table.size() == 1 and builds.is_empty()
				takes.append([worth(c) + 0.15 + (1.0 if empties and sweeps else 0.0), chance[c % 13 + 1]])
		takes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var expected := 0.0
		var none_better := 1.0
		for take in takes:
			expected += take[0] * take[1] * none_better
			none_better *= 1.0 - take[1]
		return expected


# ---- the odds on what has not been seen --------------------------------------------------------------

class _Odds:
	## held[k]: the chance that the other side holds a card of kind k (1..10 a number, 11..13 J Q K).
	var held: PackedFloat64Array  # with the cards it holds now, or its next four
	var fresh: PackedFloat64Array  # with four new cards
	var sweeps := true

	func _init(view: Dictionary) -> void:
		sweeps = view["options"].get("sweeps", true)
		var count := PackedInt32Array()
		count.resize(14)
		for c: int in view["unseen"]:
			count[c % 13 + 1] += 1
		var total: int = view["unseen"].size()
		var k: int = view["other_count"]
		if k == 0 and view["pack_left"] > 0:
			k = 4
		held = _chances(count, total, k)
		fresh = _chances(count, total, 4 if view["pack_left"] > 0 else k)

	static func _chances(count: PackedInt32Array, total: int, k: int) -> PackedFloat64Array:
		var out := PackedFloat64Array()
		out.resize(14)
		for kind in range(1, 14):
			var miss := 1.0
			if count[kind] > 0:
				for i in mini(k, total):
					miss *= maxf(0.0, float(total - count[kind] - i)) / float(total - i)
			out[kind] = 1.0 - miss
		return out


# ---- level 1 -----------------------------------------------------------------------------------------

static func _appraise(view: Dictionary, odds: _Odds, action: Dictionary) -> float:
	var seat: int = view["seat"]
	var card: int = action["card"]
	var table: Array = (view["table"] as Array).duplicate()
	var builds: Array = []  # [value, worth, cards, owner, id]
	for b in view["builds"]:
		var worth := 0.0
		for c: int in b["cards"]:
			worth += _Cards.worth(c)
		builds.append([b["value"], worth, b["cards"].size(), b["owner"], b["id"]])
	var score := 0.0
	if action["type"] == "trail":
		table.append(card)
		score -= 0.12 * _Cards.worth(card)
	else:
		var moved := _Cards.worth(card)
		for c: int in action["loose"]:
			table.erase(c)
			moved += _Cards.worth(c)
		if action["type"] == "capture":
			for i in range(builds.size() - 1, -1, -1):
				if action["builds"].has(builds[i][4]):
					moved += builds[i][1]
					builds.remove_at(i)
			score += moved
			if table.is_empty() and builds.is_empty() and odds.sweeps:
				score += 1.0
		else:
			var count: int = action["loose"].size() + 1
			for i in range(builds.size() - 1, -1, -1):
				if builds[i][4] == action["onto"]:
					moved += builds[i][1]
					count += builds[i][2]
					builds.remove_at(i)
			builds.append([action["value"], moved, count, seat, -1])
	var sure := 0  # values the other side has shown it holds
	for b in builds:
		if b[3] == seat:
			var p := odds.held[b[0]]
			score += _HOPE * (1.0 - p) * (b[1] + 0.15)
		else:
			sure |= 1 << b[0]
	return score - _FEAR * _Cards.threat(table, builds, odds.held, sure, odds.sweeps)


# ---- level 2 -----------------------------------------------------------------------------------------

## One way the cards could lie, small enough to copy at every move of a playout.
class _World:
	var me := 0
	var turn := 0
	var hands: Array = [[], []]
	var table: Array = []
	var builds: Array = []  # [id, value, cards, owner, multiple]; replaced, never changed in place
	## Taken so far, as [cards, cards, spades, spades, points, points], seat 0 before seat 1.
	var tally := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var last := -1
	var more_deals := false
	var leader := 0  # who plays first in the next deal
	var search_from := 1
	var odds: _Odds

	func copy() -> _World:
		var w := _World.new()
		w.me = me
		w.turn = turn
		w.hands = [hands[0].duplicate(), hands[1].duplicate()]
		w.table = table.duplicate()
		w.builds = builds.duplicate()
		w.tally = tally.duplicate()
		w.last = last
		w.more_deals = more_deals
		w.leader = leader
		w.search_from = search_from
		w.odds = odds
		return w

	func pile(seat: int, c: int) -> void:
		tally[seat] += 1
		if c >= 39:
			tally[2 + seat] += 1
		tally[4 + seat] += int(_Cards.points(c))

	## The move the search is about, which may be anything the rules allow.
	func play(action: Dictionary) -> void:
		var seat := turn
		var card: int = action["card"]
		hands[seat].erase(card)
		turn = 1 - seat
		if action["type"] == "trail":
			table.append(card)
			return
		for c in action["loose"]:
			table.erase(c)
		if action["type"] == "capture":
			pile(seat, card)
			for c: int in action["loose"]:
				pile(seat, c)
			for i in range(builds.size() - 1, -1, -1):
				if action["builds"].has(builds[i][0]):
					for c: int in builds[i][2]:
						pile(seat, c)
					builds.remove_at(i)
			after_take(seat)
			return
		var added: Array = [card]
		added.append_array(action["loose"])
		var id: int = action["onto"]
		for i in range(builds.size() - 1, -1, -1):
			if builds[i][0] == id:
				added.append_array(builds[i][2])
				builds.remove_at(i)
		builds.append([id, action["value"], added, seat, true])

	func after_take(seat: int) -> void:
		last = seat
		if table.is_empty() and builds.is_empty() and odds.sweeps:
			tally[4 + seat] += 1

	## The loose cards and the build (its index, or -1) that `card` would take.
	func take_of(card: int) -> Array:
		var r := card % 13
		if r >= 10:
			var found := -1
			for c: int in table:
				if c % 13 == r and (found < 0 or c >= 39):
					found = c
			return [] if found < 0 else [[found], -1]
		var loose := _Cards.takeable(r + 1, table)
		var at := -1
		for i in builds.size():
			if builds[i][1] == r + 1:
				at = i
		return [] if loose.is_empty() and at < 0 else [loose, at]

	func do_take(card: int, take: Array) -> void:
		var seat := turn
		hands[seat].erase(card)
		pile(seat, card)
		for c: int in take[0]:
			table.erase(c)
			pile(seat, c)
		if take[1] >= 0:
			for c: int in builds[take[1]][2]:
				pile(seat, c)
			builds.remove_at(take[1])
		turn = 1 - seat
		after_take(seat)

	func owns_a_build() -> bool:
		for b in builds:
			if b[3] == turn:
				return true
		return false

	## For the search: take with this card if it can, lay it down if not. False when neither is allowed.
	func play_card(card: int) -> bool:
		var take := take_of(card)
		if not take.is_empty():
			# The only card for a build of one's own may not be spent on something else.
			for b in builds:
				if b[3] == turn and b[1] == card % 13 + 1 and take[1] < 0:
					return false
			do_take(card, take)
			return true
		if owns_a_build():
			return false
		hands[turn].erase(card)
		table.append(card)
		turn = 1 - turn
		return true

	## The quick player of the playouts: the richest take, else the card it can best spare.
	func greedy() -> void:
		var best_card := -1
		var best_take: Array = []
		var best := -1.0
		var spare := -1
		var cost := 1000.0
		for card: int in hands[turn]:
			var take := take_of(card)
			if take.is_empty():
				var c := _Cards.worth(card) + (0.08 if card % 13 < 4 else 0.0)
				if c < cost:
					cost = c
					spare = card
				continue
			var gain := _Cards.worth(card)
			for c: int in take[0]:
				gain += _Cards.worth(c)
			if take[1] >= 0:
				for c: int in builds[take[1]][2]:
					gain += _Cards.worth(c)
			if odds.sweeps and take[0].size() == table.size() and builds.size() == (1 if take[1] >= 0 else 0):
				gain += 1.0
			if gain > best:
				best = gain
				best_card = card
				best_take = take
		if best_card >= 0:
			do_take(best_card, best_take)
			return
		hands[turn].erase(spare)
		table.append(spare)
		turn = 1 - turn

	## Points ahead (or behind) for `me` as things stand when the hands are empty.
	func worth_now() -> float:
		var other := 1 - me
		if not more_deals:
			if last >= 0:
				for c: int in table:
					pile(last, c)
				for b in builds:
					for c: int in b[2]:
						pile(last, c)
				table = []
				builds = []
			return tally[4 + me] - tally[4 + other] + 3.0 * signf(tally[me] - tally[other]) + signf(tally[2 + me] - tally[2 + other])
		var value := float(tally[4 + me] - tally[4 + other])
		value += 3.0 * clampf((tally[me] - tally[other]) / (sqrt(float(52 - tally[0] - tally[1])) + 1.0), -1.0, 1.0)
		value += clampf((tally[2 + me] - tally[2 + other]) / (sqrt(float(13 - tally[2] - tally[3])) + 0.5), -1.0, 1.0)
		if not table.is_empty():
			var waiting := _Cards.threat(table, [], odds.fresh, 0, odds.sweeps)
			value += waiting * (0.7 if leader == me else -0.7)
		return value

	## Every order of playing the cards that are left, each side choosing what is best for itself.
	func search(alpha: float, beta: float) -> float:
		if hands[turn].is_empty():
			if hands[1 - turn].is_empty():
				return worth_now()
			turn = 1 - turn
		var mine := turn == me
		var best := -INF if mine else INF
		var moved := false
		for card: int in hands[turn]:
			var next := copy()
			if not next.play_card(card):
				continue
			moved = true
			var value := next.search(alpha, beta)
			if mine:
				best = maxf(best, value)
				alpha = maxf(alpha, value)
			else:
				best = minf(best, value)
				beta = minf(beta, value)
			if alpha >= beta:
				break
		return best if moved else worth_now()

	## To the end of the deal: quick moves while there are many cards, every order once there are few.
	func finish() -> float:
		while not hands[0].is_empty() or not hands[1].is_empty():
			if not more_deals or (hands[0].size() <= search_from and hands[1].size() <= search_from):
				return search(-INF, INF)
			if hands[turn].is_empty():
				turn = 1 - turn
			greedy()
		return worth_now()


static func _root(view: Dictionary, odds: _Odds) -> _World:
	var w := _World.new()
	w.me = view["seat"]
	w.turn = view["seat"]
	w.odds = odds
	w.hands[w.me] = (view["hand"] as Array).duplicate()
	w.table = (view["table"] as Array).duplicate()
	for b in view["builds"]:
		w.builds.append([b["id"], b["value"], b["cards"], b["owner"], b["multiple"]])
	for seat in 2:
		for c: int in view["taken"][seat]:
			w.pile(seat, c)
		if odds.sweeps:
			w.tally[4 + seat] += view["sweeps"][seat]
	var last = view["last_capturer"]
	w.last = last
	w.more_deals = view["pack_left"] > 0
	w.leader = 1 - int(view["dealer"])
	w.search_from = _SEARCH_FROM
	return w


## A hand the other side could be holding: it has shown a card for each build it owns, the rest is
## drawn from what has not been seen.
static func _deal_other(view: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pool: Array = (view["unseen"] as Array).duplicate()
	var count: int = mini(view["other_count"], pool.size())
	var out: Array = []
	for b in view["builds"]:
		if b["owner"] == view["seat"] or out.size() >= count:
			continue
		var fitting: Array = pool.filter(func(c: int) -> bool: return c % 13 + 1 == b["value"])
		if not fitting.is_empty():
			var c: int = fitting[rng.randi() % fitting.size()]
			pool.erase(c)
			out.append(c)
	while out.size() < count:
		var i := rng.randi() % pool.size()
		out.append(pool[i])
		pool[i] = pool[pool.size() - 1]
		pool.pop_back()
	return out


## The index of the move that does best over the possible worlds. Every move meets the same worlds.
static func _search(view: Dictionary, odds: _Odds, actions: Array, opinions: Array, rng: RandomNumberGenerator) -> int:
	var order: Array = range(actions.size())
	order.sort_custom(func(a: int, b: int) -> bool: return opinions[a] > opinions[b])
	var tried: Array = order.slice(0, _CANDIDATES)
	var known: bool = view["unseen"].size() <= view["other_count"]
	var worlds := 1 if known else clampi(_PLAYOUTS / tried.size(), _FEWEST_WORLDS, _MOST_WORLDS)
	var root := _root(view, odds)
	var other := 1 - root.me
	var totals := PackedFloat64Array()
	totals.resize(tried.size())
	for n in worlds:
		var theirs := _deal_other(view, rng)
		for k in tried.size():
			var world := root.copy()
			world.hands[other] = theirs.duplicate()
			world.play(actions[tried[k]])
			totals[k] += world.finish()
	var best := 0
	var best_value := -INF
	for k in tried.size():
		var value: float = totals[k] / worlds + _PRIOR * opinions[tried[k]]
		if value > best_value:
			best_value = value
			best = tried[k]
	return best
