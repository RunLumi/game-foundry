extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with
## the game's own gardens and moves.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Solver = preload("res://scripts/solver.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Gardens.count()), 0)


## Garden `i` after the first `trips` trips of its solution (99: done); some other gardens count as done.
static func stage(h, i: int, trips: int) -> void:
	h.sheets.close_sheets()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	for part in Gardens.PARTS.size():
		for k in [22, 14, 9, 6, 3, 1][part]:
			d["done"][str(part * Gardens.EACH + k)] = 1 if k % 7 == 5 else 2
	d["done"].erase(str(i))
	d["finished"] = d["done"].size()
	d["garden"] = i
	h._adopt(d)
	for group in journeys(h).slice(0, trips):
		h._roll(group)


## The shortest solution from here, cut into trips of one pumpkin each.
static func journeys(h) -> Array:
	var out := []
	var last := 0
	for p in Solver.solve(h.garden, h.boxes, h.man)["way"]:
		if p[0] != last:
			out.append([])
		out[-1].append(p)
		last = Garden.go(p[0], p[1])
	return out


## The hint, without waiting for the worker thread.
static func ask(h, times: int) -> void:
	var was: bool = h.instant
	h.instant = true
	for _k in times:
		h.on_hint()
	h.instant = was


static func play(h, n: int) -> void:
	for _k in n:
		if h.solved:
			h.on_next()
			continue
		var before: Array = [h.boxes, h.man]
		for _tap in 3:
			if [h.boxes, h.man] == before and not h.solved:
				ask(h, 1)


## "day+mid" or "dusk+menu" sets the look first; "+bigtext" switches Larger text on; "garden84", "garden84m2" and
## "garden84done" open a garden by its place on the farm, after some or all of its trips; "+pick" chooses a pumpkin.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part.begins_with("garden") and part.length() > 6 and part[6].is_valid_int():
			var name := part.trim_prefix("garden")
			var i := name.get_slice("m", 0).to_int()
			stage(h, i, 99 if name.ends_with("done") else name.get_slice("m", 1).to_int() if name.contains("m") else 0)
		else:
			_state(h, part)


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"mid":
			stage(h, 64, 4)
		"big":  # seven wide and nine tall, or as near as there is
			stage(h, biggest(), 2)
		"wide":
			stage(h, widest(), 0)
		"picked":
			stage(h, 64, 3)
			_state(h, "pick")
		"pick":
			pick_best(h)
		"spoil":
			spoil(h)
		"ask":
			ask(h, 2)
		"held":
			for i in range(30, Gardens.count()):
				stage(h, i, 0)
				for bit in Garden.each(h.boxes):
					h.pick(bit)
					if h.said == "held":
						return
		"far", "no", "badger":
			stage(h, 64, 0)
			_say(h, mode)
		"stuck":
			stage(h, 64, 1)
			spoil(h)
		"which", "where":
			stage(h, 64, 3)
			ask(h, 2 if mode == "where" else 1)
		"back":
			stage(h, 64, 1)
			spoil(h)
			ask(h, 1)
		"think":
			stage(h, 64, 1)
			h._say("think")
		"done":
			stage(h, 64, 99)
		"done1":
			stage(h, 5, 99)
		"gardens":
			h.sheets.open_gardens()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()


static func _say(h, what: String) -> void:
	if what == "badger":
		h.on_square(h.man)
		return
	if what == "no":
		pick_best(h)
	for i in range(h.index, Gardens.count()):
		for bit in Garden.each(h.garden["floor"] & ~h.boxes):
			if what == "no" and not h.trips.has(bit) and h.picked:
				h.on_square(bit)
				return
			if what == "far" and not bit & Garden.reach(h.garden, h.boxes, h.man):
				h.on_square(bit)
				return
		stage(h, i + 1, 0)


## The pumpkin with the most places to go.
static func pick_best(h) -> void:
	var best := 0
	var most := 0
	for bit in Garden.each(h.boxes):
		var n := Garden.trips(h.garden, h.boxes, h.man, bit).size()
		if n > most and not bit & h.garden["goals"]:
			most = n
			best = bit
	h.pick(best)


## Rolls a pumpkin to where it can never leave.
static func spoil(h) -> void:
	for bit in Garden.each(h.boxes):
		var ways := Garden.trips(h.garden, h.boxes, h.man, bit)
		for to in ways:
			if Garden.stuck(h.garden, (h.boxes ^ bit) | to):
				h._roll(ways[to])
				return


static func biggest() -> int:
	var best := 0
	for i in Gardens.count():
		if Gardens.open(i)["w"] * Gardens.open(i)["h"] > Gardens.open(best)["w"] * Gardens.open(best)["h"]:
			best = i
	return best


static func widest() -> int:
	var best := 0
	for i in Gardens.count():
		if Gardens.open(i)["w"] > Gardens.open(best)["w"]:
			best = i
	return best
