extends RefCounted
## One round: the mixed bag, the hands, the table and whose turn it is. It only accepts legal plays and has
## no idea who is a person. Seat 0 is the player. Pure, saved with to_dict().

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")

const DEAL := 14

var bag: Array = []  # all 106 tiles in the order they were mixed
var taken := 0  # how many have left the bag
var seats := 2
var shift := 0  # seat s got the hand number (s + shift) % seats
var hands: Array = []
var table: Array = []
var opened: Array = []  # has this seat made its first play?
var first := 30  # what a first play must add up to; 0 when any play may be the first
var turn := 0
var idle := 0  # turns in a row without a tile laid or taken
var drew: Array = []  # how many tiles each seat took after the deal
var lemons: Array = []  # how many lemons each seat got
var winners: Array = []
var by_block := false  # it ended because nobody could go on


static func deal(seed_no: int, seat_count: int, shift_by: int, first_sum: int) -> RefCounted:
	return deal_bag(Tiles.mixed(seed_no), seat_count, shift_by, first_sum)


## A round with a bag that is mixed already, so that the same one can be played from another seat.
static func deal_bag(mixed: Array, seat_count: int, shift_by: int, first_sum: int) -> RefCounted:
	var r = new()
	r.bag = mixed.duplicate()
	r.seats = seat_count
	r.shift = posmod(shift_by, seat_count)
	r.first = first_sum
	for s in seat_count:
		var at: int = (s + r.shift) % seat_count * DEAL
		r.hands.append(r.bag.slice(at, at + DEAL))
		r.opened.append(first_sum == 0)
		r.drew.append(0)
		r.lemons.append(r.hands[s].filter(Tiles.is_lemon).size())
	r.taken = seat_count * DEAL
	r.turn = posmod(-r.shift, seat_count)  # hand number 0 begins
	return r


func left() -> int:
	return bag.size() - taken


func is_over() -> bool:
	return not winners.is_empty()


## "" when `after` is a legal table for the seat whose turn it is, else what is wrong:
## "tiles", "none", "group", "locked" or "first".
func problem(after: Array) -> String:
	var had := {}
	for group in table:
		for id in group:
			had[id] = true
	var hand: Array = hands[turn]
	var seen := {}
	var own := 0
	for group in after:
		for id in group:
			if seen.has(id) or not (had.has(id) or id in hand):
				return "tiles"
			seen[id] = true
			own += 0 if had.has(id) else 1
	for id in had:
		if not seen.has(id):
			return "tiles"
	if own == 0:
		return "none"
	var sum := 0
	for group in after:
		var read := Groups.read(group)
		if read.is_empty():
			return "group"
		var old: int = group.filter(func(id: int) -> bool: return had.has(id)).size()
		if not opened[turn]:
			if old > 0 and not _untouched(group):
				return "locked"
			if old == 0:
				sum += int(read["sum"])
	return "first" if not opened[turn] and sum < first else ""


func _untouched(group: Array) -> bool:
	for g in table:
		if g.size() == group.size() and g.all(func(id: int) -> bool: return id in group):
			return true
	return false


## Lays `after` as the new table. False, and nothing happens, when it is not legal.
func play(after: Array) -> bool:
	if is_over() or problem(after) != "":
		return false
	var laid := {}
	for group in after:
		for id in group:
			laid[id] = true
	hands[turn] = (hands[turn] as Array).filter(func(id: int) -> bool: return not laid.has(id))
	table = after.map(func(g: Array) -> Array: return Groups.read(g)["tiles"])
	opened[turn] = true
	idle = 0
	if hands[turn].is_empty():
		winners = [turn]
	else:
		_next()
	return true


## Takes one tile, or passes when the bag is empty. Returns the tile, or -1.
func take() -> int:
	if is_over():
		return -1
	var got := -1
	if left() > 0:
		got = bag[taken]
		taken += 1
		hands[turn] = hands[turn] + [got]
		drew[turn] += 1
		lemons[turn] += 1 if Tiles.is_lemon(got) else 0
		idle = 0
	else:
		idle += 1
	if idle >= seats:
		by_block = true
		var least: int = hands.map(Tiles.total).min()
		winners = range(seats).filter(func(s: int) -> bool: return Tiles.total(hands[s]) == least)
	else:
		_next()
	return got


func _next() -> void:
	turn = (turn + 1) % seats


## What the round is worth: the others lose what they still hold (less the winner's own, when it was
## blocked), and the winner gets it. Winners who tie share.
func points() -> Array:
	var out: Array = []
	if not is_over():
		return out
	var least := Tiles.total(hands[winners[0]])
	var pot := 0
	for s in seats:
		var loss: int = 0 if s in winners else Tiles.total(hands[s]) - least
		out.append(-loss)
		pot += loss
	for k in winners.size():  # what does not divide goes to the first of them
		out[winners[k]] = pot / winners.size() + (pot % winners.size() if k == 0 else 0)
	return out


func to_dict() -> Dictionary:
	return {"bag": bag, "taken": taken, "shift": shift, "hands": hands, "table": table, "opened": opened, "first": first,
		"turn": turn, "idle": idle, "drew": drew, "lemons": lemons, "winners": winners, "by_block": by_block}


## null unless every tile is in exactly one place and every field makes sense.
static func from_dict(raw: Variant) -> RefCounted:
	if not raw is Dictionary:
		return null
	var r = new()
	r.bag = _ints(raw.get("bag"), 0, Tiles.COUNT - 1)
	r.taken = _int(raw.get("taken"), 0, Tiles.COUNT)
	if r.bag.size() != Tiles.COUNT or r.taken < 0 or not raw.get("hands") is Array or not raw.get("table") is Array:
		return null
	r.seats = (raw["hands"] as Array).size()
	if r.seats < 2 or r.seats > 4 or r.taken < r.seats * DEAL:
		return null
	var seen := {}
	var places: Array = [r.bag.slice(r.taken)]
	for h in raw["hands"]:
		r.hands.append(_ints(h, 0, Tiles.COUNT - 1))
		places.append(r.hands[-1])
	for g in raw["table"]:
		var group := _ints(g, 0, Tiles.COUNT - 1)
		if not Groups.is_good(group):
			return null
		r.table.append(group)
		places.append(group)
	var held := 0
	for place in places:
		for id in place:
			seen[id] = true
			held += 1
	if held != Tiles.COUNT or seen.size() != Tiles.COUNT:
		return null
	r.shift = _int(raw.get("shift"), 0, r.seats - 1)
	r.turn = _int(raw.get("turn"), 0, r.seats - 1)
	r.first = _int(raw.get("first"), 0, 30)
	r.idle = _int(raw.get("idle"), 0, r.seats)
	r.drew = _ints(raw.get("drew"), 0, Tiles.COUNT)
	r.lemons = _ints(raw.get("lemons"), 0, 2)
	r.winners = _ints(raw.get("winners"), 0, r.seats - 1)
	r.by_block = raw.get("by_block") is bool and raw["by_block"]
	r.opened = raw["opened"] if raw.get("opened") is Array else []
	if r.shift < 0 or r.turn < 0 or not r.first in [0, 30] or r.idle < 0 or r.drew.size() != r.seats or r.lemons.size() != r.seats \
			or r.opened.size() != r.seats or not r.opened.all(func(v: Variant) -> bool: return v is bool):
		return null
	if r.winners.is_empty() == (r.hands.any(func(h: Array) -> bool: return h.is_empty()) or r.idle >= r.seats):
		return null
	return r


static func _int(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)) or float(v) < lo or float(v) > hi:
		return -1
	return int(v)


static func _ints(v: Variant, lo: int, hi: int) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			var n := _int(x, lo, hi)
			if n < 0:
				return []
			out.append(n)
	return out
