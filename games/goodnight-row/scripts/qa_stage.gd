extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with
## the game's own houses and presses.

const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Houses.count()), 0)


## House `i` with the first `right` presses of a shortest way made; some earlier houses count as asleep.
static func stage(h, i: int, right: int) -> void:
	h.pages.close()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	for street in Houses.STREETS.size():
		for k in [24, 15, 9, 6, 3, 1][street]:
			var n := str(street * Houses.EACH + k)
			d["done"][n] = Save.ALONE if k % 4 == 1 else Save.HELPED if k % 7 == 5 else Save.FEWEST
			var one: Dictionary = Houses.all()[street * Houses.EACH + k]
			d["boards"][n] = [Lights.shortest(one["front"], one["start"]), int(one["par"]) + (2 if d["done"][n] == Save.ALONE else 0)]
	d["done"].erase(str(i))
	d["boards"].erase(str(i))
	d["finished"] = d["done"].size()
	d["house"] = i
	h._adopt(d)
	for _k in right:
		if h.solved:
			break
		var way := Lights.shortest(h.house["front"], h.lit)
		for w in int(h.house["front"]["n"]):
			if way >> w & 1:
				h.on_press(w)
				break
	h.ring = -1
	h.render(false)


## `n` presses, each where the hint would make it.
static func play(h, n: int) -> void:
	for _k in n:
		if h.solved:
			h.on_next()
			continue
		h.on_hint()
		h.on_hint()


## "day+mid" or "dusk+menu" sets the look first; "+bigtext" switches Larger text on; "house84", "house84m2" and
## "house84done" open a house by its place in the row, with some or all presses of a shortest way.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part.begins_with("l-"):  # a language, for example "l-de"
			h.data["lang"] = part.trim_prefix("l-")
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part.begins_with("house") and part.length() > 5 and part[5].is_valid_int():
			var name := part.trim_prefix("house")
			var i := name.get_slice("m", 0).to_int()
			stage(h, i, 99 if name.ends_with("done") else name.get_slice("m", 1).to_int() if name.contains("m") else 0)
		else:
			_state(h, part)


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.pages.close()
			var d := Save.defaults()
			d["lang"] = h.data["lang"]
			d["look"] = h.data["look"]
			h._adopt(d)
		"mid":
			stage(h, 128, 2)
		"big":  # the most windows there are
			stage(h, 165, 3)
		"tower":
			stage(h, 134, 1)
		"hint":
			stage(h, 70, 2)
			h.on_hint()
		"astray":  # a press that no shortest way needs; the hint points back at it
			stage(h, 40, 0)
			var way := Lights.shortest(h.house["front"], h.lit)
			for w in int(h.house["front"]["n"]):
				if not way >> w & 1:
					h.on_press(w)
					if Lights.shortest(h.house["front"], h.lit) >> w & 1:
						break
					h.on_undo()
			h.on_hint()
		"done":
			stage(h, 100, 99)
		"done1":
			stage(h, 0, 99)
		"houses":
			h.pages.open_houses()
		"street3", "street4", "street5", "street6":  # the row, scrolled to one street
			h.pages.open_houses()
			for _k in 4:
				await h.get_tree().process_frame
			var head: Control = h.page_layer.find_child("Street_%d" % (mode.right(1).to_int() - 1), true, false)
			var sc: Node = head.get_parent()
			while not sc is ScrollContainer:
				sc = sc.get_parent()
			sc.scroll_vertical = int(head.position.y)
		"menu":
			h.pages.open_menu()
		"help":
			h.pages.open_help()
