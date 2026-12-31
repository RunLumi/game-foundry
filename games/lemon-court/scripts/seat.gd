extends RefCounted
## The three who play against you. Each gets the table, its own hand and whether the bag is empty, nothing else: not
## what is in the bag, not your tiles, not how many you hold. All three lay what they see at once; nobody saves up. Pure, runs in a worker
## thread.
##   hen   lays groups from her hand and adds to the ends of groups; never takes a group apart
##   goat  also takes one group at a time apart
##   cat   sees every play there is, and keeps a lemon until it is worth it or the end is near

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Solver = preload("res://scripts/solver.gd")

const WHO := ["hen", "goat", "cat"]
const NAMES := {"hen": "Pia", "goat": "Otto", "cat": "Nera"}
const KEEP_LEMON := -1500  # the cat lays a lemon only when two more tiles go with it


## The new table, or [] to take a tile.
static func choose(who: String, table: Array, hand: Array, opened: bool, first: int, bag_empty: bool = false) -> Array:
	if not opened:
		return opening(table, hand, first)
	match who:
		"cat":
			return _cat(table, hand, bag_empty)
		"goat":
			return _one_at_a_time(_simple(table, hand), table, hand)
	var out := _simple(table, hand)
	return out if _count(out) > _count(table) else []


## The highest first play from the hand alone, when it is enough.
static func opening(table: Array, hand: Array, first: int) -> Array:
	var s := Solver.solve([], hand, true)
	if s.is_empty() or (s["groups"] as Array).is_empty():
		return []
	var sum := 0
	for g in s["groups"]:
		sum += int(Groups.read(g)["sum"])
	return table + s["groups"] if sum >= first else []


## Every play there is for a person or the cat: {} or {"table", "used"}.
static func best(table: Array, hand: Array, opened: bool, first: int) -> Dictionary:
	if not opened:
		var o := opening(table, hand, first)
		return {} if o.is_empty() else {"table": o, "used": _new_in(o, table)}
	var out := _simple(table, hand)
	var s := Solver.solve(_flat(table), hand)
	if s.is_empty() or (s["used"] as Array).is_empty():
		return {}
	if _count(out) - _count(table) >= (s["used"] as Array).size():
		return {"table": out, "used": _new_in(out, table)}  # the same number without taking anything apart
	return {"table": s["groups"], "used": s["used"]}


static func _cat(table: Array, hand: Array, bag_empty: bool) -> Array:
	var all := best(table, hand, true, 0)
	if all.is_empty():
		return []
	if all["used"].size() == hand.size():
		return all["table"]
	if not hand.any(Tiles.is_lemon):
		return all["table"]
	var s := Solver.solve(_flat(table), hand, false, KEEP_LEMON)
	if not (s["used"] as Array).is_empty():
		return s["groups"]
	return all["table"] if hand.size() < 5 or bag_empty else []  # late, a kept lemon only costs


static func _simple(table: Array, hand: Array) -> Array:
	var own := Solver.solve([], hand)
	var out: Array = table.duplicate(true)
	out.append_array(own["groups"])
	var rest: Array = hand.filter(func(id: int) -> bool: return not id in own["used"])
	var again := true
	while again:
		again = false
		for id in rest.duplicate():
			if Tiles.is_lemon(id) and rest.size() > 1:
				continue
			for i in out.size():
				var read := Groups.read(out[i] + [id])
				if not read.is_empty():
					out[i] = read["tiles"]
					rest.erase(id)
					again = true
					break
	return out


static func _one_at_a_time(out: Array, table: Array, hand: Array) -> Array:
	var again := true
	while again:
		again = false
		var rest := _rest(out, hand)
		if rest.is_empty():
			break
		for i in out.size():
			var s := Solver.solve(out[i], rest)
			if not s.is_empty() and not (s["used"] as Array).is_empty():
				out.remove_at(i)
				out.append_array(s["groups"])
				again = true
				break
	return out if _count(out) > _count(table) else []


static func _rest(table: Array, hand: Array) -> Array:
	var on := {}
	for id in _flat(table):
		on[id] = true
	return hand.filter(func(id: int) -> bool: return not on.has(id))


static func _new_in(after: Array, before: Array) -> Array:
	return _rest(before, _flat(after))


static func _flat(table: Array) -> Array:
	var out: Array = []
	for g in table:
		out.append_array(g)
	return out


static func _count(table: Array) -> int:
	return _flat(table).size()
