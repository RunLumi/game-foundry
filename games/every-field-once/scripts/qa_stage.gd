extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached
## with the game's own maps and moves.

const Rules = preload("res://scripts/rules.gd")
const Parish = preload("res://scripts/parish.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Parish.count()), 0)


## The squares of a map's road in the order a cart would pass them, from its first square and back to it.
static func round_trip(b) -> Array:
	var start := -1
	for e in b.ne:
		if b.answer[e] == Rules.ON:
			start = b.ends[e].x
			break
	var out: Array = [start]
	var before := -1
	var c := start
	while out.size() <= b.w * b.h:
		var nxt := -1
		for e in b.of[c]:
			if b.answer[e] == Rules.ON:
				var o: int = b.ends[e].y if b.ends[e].x == c else b.ends[e].x
				if o != before:
					nxt = o
					break
		before = c
		c = nxt
		out.append(c)
		if c == start:
			break
	return out


## The whole road of a map, as it is saved.
static func whole(i: int) -> String:
	var b = Parish.board(i)
	var road: Array = []
	for e in b.ne:
		road.append(b.answer[e] == Rules.ON)
	return Save.line(road)


## Map `i` with the first `right` stretches of its road laid, as a finger would lay them; some other maps
## count as finished.
static func stage(h, i: int, right: int) -> void:
	h.pages.close()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	for p in Parish.PARISHES.size():
		for k in [24, 15, 9, 6, 3, 1][p]:
			var j: int = p * Parish.EACH + k
			d["done"][str(j)] = Save.HELPED if k % 7 == 5 else Save.ALONE
			d["roads"][str(j)] = whole(j)
	d["done"].erase(str(i))
	d["roads"].erase(str(i))
	d["finished"] = d["done"].size()
	d["map"] = i
	h._adopt(d)
	var trip := round_trip(h.board)
	for k in mini(right, trip.size() - 1):
		if h.done:
			break
		h.on_stretch(trip[k], trip[k + 1])
	h.pointing = -1
	h.hint = {}
	h.render()


## `n` moves, each where the hint would make it.
static func play(h, n: int) -> void:
	for _k in n:
		if h.done:
			h.on_next()
			continue
		h.on_hint()
		h.on_hint()


## "day+mid" or "night+menu" sets the look first; "+bigtext" switches Larger text on and "+contrast" High
## contrast; "map84", "map84m9" and "map84done" open a map by its place, with some or all of its road laid.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "night"]:
			h.data["look"] = part
			h.rebuild()
		elif part.begins_with("l-"):  # a language, for example "l-de"
			h.data["lang"] = part.trim_prefix("l-")
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part == "contrast":
			Display.set_high_contrast(true)
			h.rebuild()
		elif part.begins_with("map") and part.length() > 3 and part[3].is_valid_int():
			var name := part.trim_prefix("map")
			var i := name.get_slice("m", 0).to_int()
			stage(h, i, 999 if name.ends_with("done") else name.get_slice("m", 1).to_int() if name.contains("m") else 0)
		else:
			_state(h, part)
	# a look or a size chosen after the state: show the state again in it
	h.render()


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.pages.close()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"mid":
			stage(h, 100, 11)
		"big":  # a map of the last parish, seven by eight
			stage(h, 170, 22)
		"last":
			stage(h, 179, 0)
		"hint":
			stage(h, 70, 6)
			h.on_hint()
		"astray":  # a stretch that is not part of the road; the hint points at it
			stage(h, 40, 5)
			for e in h.board.ne:
				if h.board.answer[e] != Rules.ON and not h.road[e]:
					h.on_stretch(h.board.ends[e].x, h.board.ends[e].y)
					break
			h.on_hint()
		"trouble":  # a fork
			stage(h, 100, 9)
			var deg: PackedInt32Array = h.board.degrees(h.road)
			for e in h.board.ne:
				if not h.road[e] and (deg[h.board.ends[e].x] == 2 or deg[h.board.ends[e].y] == 2):
					h.on_stretch(h.board.ends[e].x, h.board.ends[e].y)
					break
		"done":
			stage(h, 100, 999)
		"done1":
			stage(h, 0, 999)
		"maps":  # the first parish half done, its lane laid so far
			stage(h, 15, 4)
			for k in 17:
				if k not in [11, 15]:
					h.data["done"][str(k)] = Save.ALONE
					h.data["roads"][str(k)] = whole(k)
			h.pages.open_parish()
		"menu":
			h.pages.open_menu()
		"help":
			h.pages.open_help()
