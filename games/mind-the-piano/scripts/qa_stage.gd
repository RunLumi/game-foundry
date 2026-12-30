extends RefCounted
## QA hooks for the play screen: stages a named moment, for tests, tools/qa_shot.gd and the store
## pictures. Every position is reached by legal moves from the start of a room.
## Modes: launch, mid, pick, hint, hint2, win, solved, hard, late, menu, help, why, rooms, roomN.
## Options follow "+": day, dusk, large, contrast, or a language code, as in "mid+dusk+de".

const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")


static func reset(h, seed_no: int) -> void:
	h.instant = true
	h.data["best"] = {"0": R.room(0)["min"]}
	h.open_room(posmod(seed_no, R.count()), true)


## n moves along a shortest way out.
static func play(h, n: int) -> void:
	for _i in n:
		var m := Guide.next(h.room, h.pos)
		if m.is_empty():
			return
		h.move(m["piece"], m["to"])


## The rooms before i are cleared, each in its least moves, as a player who got here would have them.
static func _reach_room(h, i: int, more: Array = []) -> void:
	h.instant = true
	var best := {}
	for k in range(i):
		best[str(k)] = R.room(k)["min"]
	for k in more:
		best[str(k)] = R.room(k)["min"]
	h.data["best"] = best
	h.open_room(i, true)


static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["day", "dusk"]:
			h.data["look"] = o
			redo = true
		elif o == "large":
			Display.set_large_text(true)
		elif o == "contrast":
			Display.set_high_contrast(true)
		elif I18n.is_known(o):
			h.data["lang"] = o
			redo = true
	if redo:
		h.rebuild()
	Display.apply(h)
	h.instant = true
	_stage(h, mode)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


static func _stage(h, mode: String) -> void:
	if mode.begins_with("room") and mode.substr(4).is_valid_int():
		_reach_room(h, clampi(int(mode.substr(4)), 0, R.count() - 1))
		return
	match mode:
		"mid":
			_reach_room(h, 34)
			play(h, 6)
		"pick":
			_reach_room(h, 24)
			play(h, 4)
			_pick(h)
		"hint", "hint2", "why":
			_reach_room(h, 36)
			play(h, 5)
			h.on_hint()
			if mode != "hint":
				h.on_hint()
			if mode == "why":
				h.sheets.open_help()
		"win", "solved":
			_reach_room(h, 14)
			play(h, 1000)
		"hard":
			_reach_room(h, 59)
		"late":
			_reach_room(h, 43)
			play(h, 9)
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"rooms":
			_reach_room(h, 26, [30, 31, 32, 40])
			h.sheets.open_rooms()


## Picks the piece with the most places to go.
static func _pick(h) -> void:
	var best := -1
	var most := 1
	for i in h.pos.size():
		var n := R.reach(h.room, h.pos, i).size()
		if n > most:
			most = n
			best = i
	if best >= 0:
		h.tap_piece(best)
