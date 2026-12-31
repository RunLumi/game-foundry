extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Everything here
## goes through main.gd's own moves.

const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	h.sheets.close_sheets()
	var keep := {"lang": h.data["lang"], "look": h.data["look"], "lid": h.data["lid"], "under": h.data["under"]}
	h.data = Save.defaults()
	h.data.merge(keep, true)
	h.data["finished"] = 1
	stage(h, "umbrellas", "middle", seed_value, 0)


## A picture at a size, sawn from a seed, with `n` pieces set, from the rim inwards.
static func stage(h, id: String, size_name: String, seed_value: int, n: int) -> void:
	h.sheets.close_sheets()
	h.data["picture"] = id if Gallery.index_of(id) >= 0 else Gallery.PICTURES[0]["id"]
	h.data["size"] = size_name
	h.data["begun"] = true
	h.data["rest"] = -1
	h.data["open"][h.key()] = {"seed": seed_value, "set": []}
	h._lay_out()
	h._dress()
	play(h, n)


static func play(h, n: int) -> void:
	for _k in n:
		if h.is_done():
			return
		var left: Array = []
		for d in [0, 2, 1, 3, 4]:
			left = h.loose(d)
			if not left.is_empty():
				break
		h.set_piece(left[0])


## "day+mid" or "dusk+shelf" sets the look first; "+bigtext" switches Larger text on.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		else:
			_state(h, part)


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var lang: String = h.data["lang"]
			var look: String = h.data["look"]
			h.data = Save.defaults()
			h.data["lang"] = lang
			h.data["look"] = look
			h._adopt(h.data)
		"mid":
			stage(h, "umbrellas", "middle", 4, 22)
		"greenmid":
			stage(h, "pears", "small", 7, 14)
		"large":
			stage(h, "bookcat", "large", 9, 30)
		"figures":
			stage(h, "clocks", "middle", 21, 20)
			h.open_drawer(1)
		"chosen":
			stage(h, "greenhouse", "middle", 11, 24)
			h.on_pick(h.loose(h.here)[0])
		"wrong":
			_state(h, "chosen")
			var home: Vector2 = h._cut["pieces"][h.chosen]["home"]
			h.on_board(Vector2(fmod(home.x + 150.0, 300.0), fmod(home.y + 200.0, 400.0)))
		"hint":
			stage(h, "pears", "middle", 7, 26)
			h.on_hint()
		"lid":
			stage(h, "harbour", "middle", 5, 12)
			h.on_picture()
		"empty":
			stage(h, "lock", "small", 3, 0)
			h.set_piece(20)
			h.set_piece(21)
			h.set_piece(22)
			h.open_drawer(1)
		"last":
			stage(h, "umbrellas", "middle", 4, Cut.count("middle") - 1)
		"win":
			stage(h, "umbrellas", "middle", 4, Cut.count("middle"))
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"shelf":
			stage(h, "umbrellas", "middle", 4, 22)
			h.sheets.open_shelf()
