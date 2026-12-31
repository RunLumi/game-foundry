extends RefCounted
## Five reasons that finish every board without a guess. The hints and the tests use the same steps;
## tools/levelgen/bridge_isles_books.py is the same solver in Python.
##
##   all    an island needs every bridge it can still get
##   some   the other neighbors cannot take enough, so a bridge goes here
##   close  a bridge (or a second one) here would finish a group while others stay outside: a buoy
##   exit   the only way from a group to the rest
##   leave  without a bridge here an island could only finish by shutting its group off

const Rules = preload("res://scripts/rules.gd")

static var _crossings := {}


## What every island still needs, and how many more bridges every pair can take.
static func view(level: Dictionary, entries: Array) -> Array:
	var have := Rules.degrees(level, entries)
	var need: Array = range(have.size()).map(func(i: int) -> int: return int(level["clues"][i]) - have[i])
	var across := _across(level)
	var room: Array = []
	for e in entries.size():
		var value := int(entries[e])
		var free := true
		for f in across[e]:
			free = free and Rules.BUILT[int(entries[f])] == 0
		var pair: Array = level["edges"][e]
		room.append(maxi(0, mini(Rules.LIMIT[value] - Rules.BUILT[value], mini(need[pair[0]], need[pair[1]]))) if free else 0)
	return [need, room]


static func _across(level: Dictionary) -> Array:
	var key := hash([level["nodes"], level["edges"]])
	if not _crossings.has(key):
		if _crossings.size() > 8:
			_crossings.clear()
		_crossings[key] = Rules.crossings(level)
	return _crossings[key]


## {"rule", "add": {pair: bridges}, "limit": {pair: at most}, "isles": [islands the reason is about]}
## or {} when nothing follows (the board is finished or has a mistake).
static func next_step(level: Dictionary, entries: Array) -> Dictionary:
	var seen := view(level, entries)
	var need: Array = seen[0]
	var room: Array = seen[1]
	var count: int = need.size()
	var at: Array = range(count).map(func(i: int) -> Array: return Rules.edges_at(level, i))
	var total: Array = range(count).map(func(i: int) -> int:
		return at[i].reduce(func(sum: int, e: int) -> int: return sum + room[e], 0))
	for i in count:
		if need[i] > 0 and total[i] == need[i]:
			var add := {}
			for e in at[i]:
				if room[e] > 0:
					add[e] = room[e]
			return _step("all", add, {}, [i])
	for i in count:
		if need[i] <= 0:
			continue
		var add := {}
		for e in at[i]:
			if need[i] > total[i] - room[e]:
				add[e] = need[i] - (total[i] - room[e])
		if not add.is_empty():
			return _step("some", add, {}, [i])
	for e in room.size():
		var pair: Array = level["edges"][e]
		var last: int = need[pair[0]]
		if room[e] > 0 and last == need[pair[1]] and last <= room[e]:
			var shut := shut_group(level, entries, {e: last}, pair[0])
			if not shut.is_empty():
				return _step("close", {}, {e: Rules.BUILT[int(entries[e])] + last - 1}, shut)
	var known := {}
	for i in count:
		if known.has(i):
			continue
		var inside := Rules.group(level, entries, i)
		for j in inside:
			known[j] = true
		if inside.size() == count:
			break
		var out: Array = range(room.size()).filter(func(e: int) -> bool:
			return room[e] > 0 and inside.has(level["edges"][e][0]) != inside.has(level["edges"][e][1]))
		if out.size() == 1:
			return _step("exit", {out[0]: 1}, {}, inside)
	for i in count:
		for e in at[i]:
			if need[i] > 0 and room[e] > 0 and total[i] - room[e] == need[i]:
				var rest := {}
				for f in at[i]:
					if f != e and room[f] > 0:
						rest[f] = room[f]
				var shut := shut_group(level, entries, rest, i)
				if not shut.is_empty():
					return _step("leave", {e: 1}, {}, shut)
	return {}


static func _step(rule: String, add: Dictionary, limit: Dictionary, isles: Array) -> Dictionary:
	return {"rule": rule, "add": add, "limit": limit, "isles": isles}


## The group that these bridges would finish while other islands are left outside, or [].
static func shut_group(level: Dictionary, entries: Array, more: Dictionary, start: int) -> Array:
	var after := Rules.built(entries)
	for e in more:
		after[e] = mini(Rules.MOST, after[e] + more[e])
	var inside := Rules.group(level, after, start)
	if inside.size() == level["nodes"].size():
		return []
	var have := Rules.degrees(level, after)
	return inside if inside.all(func(i: int) -> bool: return have[i] == int(level["clues"][i])) else []


static func apply(entries: Array, step: Dictionary) -> Array:
	var out := entries.duplicate()
	for e in step["add"]:
		var value := int(out[e])
		out[e] = Rules.entry(Rules.BUILT[value] + step["add"][e], Rules.LIMIT[value])
	for e in step["limit"]:
		out[e] = Rules.entry(Rules.BUILT[int(out[e])], step["limit"][e])
	return out


## The finished board, or [] when the reasons do not reach it.
static func solve(level: Dictionary, entries: Array = []) -> Array:
	var out := entries if not entries.is_empty() else Rules.blank(level)
	while not Rules.complete(level, out):
		var step := next_step(level, out)
		if step.is_empty():
			return []
		out = apply(out, step)
	return out
