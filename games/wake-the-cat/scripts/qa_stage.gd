extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with
## the game's own rooms and moves.

const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Rooms.count()), 0)


## Room `i` with the first `right` mirrors of its answer in place; earlier rooms count as done.
static func stage(h, i: int, right: int) -> void:
	h.sheets.close_sheets()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	for part in Rooms.PARTS.size():
		for k in [22, 14, 9, 6, 3, 1][part]:
			d["done"][str(part * Rooms.EACH + k)] = 1 if k % 7 == 5 else 2
	d["done"].erase(str(i))
	d["finished"] = d["done"].size()
	var put := {}
	for m in Rooms.all()[i]["answer"].slice(0, right):
		put[Vector2i(m[0], m[1])] = int(m[2])
	if not put.is_empty():
		d["boards"][str(i)] = Save.pack(put)
	d["room"] = i
	h._adopt(d)


## `n` mirrors, each where the hint puts it.
static func play(h, n: int) -> void:
	for _k in n:
		if h.solved:
			h.on_next()
			continue
		var before: Dictionary = h.mirrors
		for _tap in 3:
			if h.mirrors == before and not h.solved:
				h.on_hint()


## "day+mid" or "dusk+menu" sets the look first; "+bigtext" switches Larger text on; "room84", "room84m2" and
## "room84done" open a room by its place in the house, with some or all of its mirrors.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part.begins_with("room") and part.length() > 4 and part[4].is_valid_int():
			var name := part.trim_prefix("room")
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
			stage(h, 52, 2)
		"big":  # the most squares there are
			stage(h, 178, 2)
		"flowers":
			stage(h, 30, 0)
		"nailed":
			stage(h, 60, 0)
		"nursery":
			stage(h, 91, 0)
		"glass":
			stage(h, 120, 0)
		"attic":
			stage(h, 150, 0)
		"woken":  # the light falls on the baby
			stage(h, 91, 0)
			woken(h)
		"full":
			stage(h, 40, 0)
			for at in Room.squares(h.room, ["."]):
				if h.mirrors.size() < h.room["n"]:
					h.on_square(at)
			for at in Room.squares(h.room, ["."]):
				if not h.mirrors.has(at) and h.mirrors.size() == h.room["n"]:
					h.on_square(at)
					break
		"spent":  # all mirrors out, and nothing gained
			_state(h, "full")
			h.said = ""
			h.render()
		"row", "column":
			for i in range(40, 90):
				stage(h, i, 1)
				h.on_hint()
				if h.said == mode:
					break
		"square":
			stage(h, 52, 1)
			h.on_hint()
			h.on_hint()
		"turn":
			stage(h, 52, 1)
			var at: Vector2i = h.mirrors.keys()[0]
			h.on_square(at) if h.mirrors[at] == Room.SLASH else h.on_undo()
			if h.mirrors.has(at) and Room.advice(h.room, h.mirrors)["do"] == "put":
				h._change({at: 3 - int(h.mirrors[at])}, at)
			h.on_hint()
		"take":
			stage(h, 52, 0)
			for at in Room.squares(h.room, ["."]):
				if not Room.answer(h.room).has(at):
					h.on_square(at)
					break
			h.on_hint()
		"done":
			stage(h, 52, 99)
		"done1":
			stage(h, 5, 99)
		"rooms":
			h.sheets.open_rooms()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()


## One mirror that sends the light to the baby.
static func woken(h) -> void:
	for at in Room.squares(h.room, ["."]):
		for kind in [Room.SLASH, Room.BACK]:
			if Room.baby_lit(h.room, Room.shine(h.room, {at: kind})["lit"]):
				h._change({at: kind}, at)
				return
