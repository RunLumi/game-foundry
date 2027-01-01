extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with the
## game's own boxes and moves.

const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, "alone", 9, seed_value)


## An open box with these dice, and a log that looks like a few evenings.
static func stage(h, mode: String, size: int, seed_value: int) -> void:
	h.sheets.close_sheets()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	d["mode"] = mode
	d["size"] = size
	d["finished"] = 89
	d["log"] = {"9": [37, 4, 452, 0, 401], "10": [6, 0, 117, 3, 96]}
	d["alone"][str(size)] = Box.open(size, seed_value)
	d["two"][str(size)] = {"box": Box.open(size, seed_value), "points": [[], []]}
	for part in Boards.PARTS.size():
		for k in [23, 12, 7, 3, 1][part]:
			d["done"][str(part * Boards.EACH + k)] = 1 if k % 6 == 4 else 2
	h._adopt(d)


static func board(h, i: int, turns: int) -> void:
	stage(h, "alone", 9, 1)
	h.data["done"].erase(str(i))
	h.open_board(i)
	for _k in turns:
		move(h)


## One whole move: choose what the hint would choose, then roll. `well` false takes the worst way instead.
static func move(h, well: bool = true) -> void:
	var was: bool = h.instant
	h.instant = true
	if Box.waiting(h.box) and not h.over:
		pick(h, well)
	if not h.over and (h.chosen() or not Box.waiting(h.box)):
		h.on_go(Rules.best_dice(h.box["size"], h.up ^ h.picked) if h.one_allowed() else 2)
	h.instant = was


static func pick(h, well: bool = true) -> void:
	var size: int = h.box["size"]
	var sum := Box.total(h.box)
	var way := Rules.best_way(size, h.up, sum)
	if h.mode == "known":
		way = Rules.safe_way(size, h.up, h.box["rolls"], h.box["turns"].size() - 1)
		if way == 0:
			way = Rules.ways(size, h.up, sum)[0]
	elif not well:
		for g in Rules.ways(size, h.up, sum):
			if Rules.forecast(size, h.up ^ g) > Rules.forecast(size, h.up ^ way):
				way = g
	if h.picked:
		for n in Rules.plates(h.picked):
			h.on_plate(n)
	for n in Rules.plates(way):
		h.on_plate(n)


static func play(h, n: int) -> void:
	for _k in n:
		if h.over:
			var was: bool = h.instant
			h.instant = true
			h.next_box()
			h.instant = was
		move(h)


## To the end of the box.
static func finish(h, well: bool = true) -> void:
	for _k in 30:
		if not h.over:
			move(h, well)


## The first dice from `from` on with which the best choices leave what `wanted` accepts.
static func seed_for(size: int, wanted: Callable, from: int = 1) -> int:
	for s in range(from, from + 4000):
		if wanted.call(Box.master(size, s)):
			return s
	return from


static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "night"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part.begins_with("board") and part.trim_prefix("board").get_slice("m", 0).is_valid_int():
			var name := part.trim_prefix("board")
			board(h, name.get_slice("m", 0).to_int(), name.get_slice("m", 1).to_int() if name.contains("m") else 0)
		elif part.begins_with("seed"):  # seed<dice>m<moves>
			var name := part.trim_prefix("seed")
			stage(h, "alone", 9, name.get_slice("m", 0).to_int())
			for _k in name.get_slice("m", 1).to_int() if name.contains("m") else 0:
				move(h)
		else:
			_state(h, part)


static func _state(h, mode: String) -> void:
	match mode:
		"first":
			h.sheets.close_sheets()
			var d := Save.defaults()
			for k in ["lang", "look"]:
				d[k] = h.data[k]
			d["alone"]["9"] = Box.open(9, 11)
			h._adopt(d)
		"fresh":
			stage(h, "alone", 9, 11)
		"rolled":
			stage(h, "alone", 9, 11)
			h.on_go(2)
		"mid":
			stage(h, "alone", 9, seed_for(9, func(n: int) -> bool: return n == 0))
			for _k in 2:
				move(h)
		"lead":  # two plates make the roll, and the sky is fair
			var best := 99.0
			var at := 1
			for s in range(1, 400):
				stage_quiet(h, s)
				h.on_go(2)
				pick(h)
				h.on_go(2)
				if not h.over:
					pick(h)
					if Rules.plates(h.picked).size() == 2 and Box.total(h.box) > 6 and h.forecast() < best:
						best = h.forecast()
						at = s
			stage(h, "alone", 9, at)
			h.on_go(2)
			pick(h)
			h.on_go(2)
			pick(h)
		"half":  # some of the plates chosen
			_state(h, "mid")
			for n in Rules.plates(h.up):
				if h.picked == 0 and h.fits & Rules.bit(n) and n < Box.total(h.box):
					h.on_plate(n)
		"chosen":
			_state(h, "mid")
			pick(h)
		"misfit":
			stage(h, "alone", 9, 1)
			for s in range(1, 200):  # a roll under 9
				stage_quiet(h, s)
				h.on_go(2)
				if Box.total(h.box) < 9:
					break
			for n in range(12, 0, -1):
				if h.said != "misfit" and h.up & Rules.bit(n) and not h.fits & Rules.bit(n):
					h.on_plate(n)
		"hint1", "hint2":
			_state(h, "mid")
			h.on_hint()
			if mode == "hint2":
				h.on_hint()
		"onedie":
			for s in range(1, 3000):
				stage_quiet(h, s)
				while not h.over and not h.one_allowed():
					move(h) if not Box.waiting(h.box) or h.chosen() else pick(h)
				if not h.over:
					break
		"onehint":
			_state(h, "onedie")
			h.on_hint()
		"end":
			stage(h, "alone", 9, seed_for(9, func(n: int) -> bool: return n > 7 and n < 16))
			finish(h, false)
		"storm":
			stage(h, "alone", 9, seed_for(9, func(n: int) -> bool: return n > 26))
			finish(h)
		"shut":
			stage(h, "alone", 9, seed_for(9, func(n: int) -> bool: return n == 0))
			finish(h)
		"account":
			_state(h, "end")
			h.sheets.open_account()
		"wide":  # twelve plates
			stage(h, "alone", 12, 5)
			for _k in 3:
				move(h)
		"ten":
			stage(h, "alone", 10, 9)
			h.on_go(2)
		"two":
			stage(h, "two", 9, 21)
			for _k in 3:
				finish(h)
				h.next_box()
			move(h)
		"twoend":
			stage(h, "two", 9, 21)
			for k in 10:
				finish(h)
				if k < 9:
					h.next_box()
		"known":
			board(h, 7, 2)
		"knownwide":
			board(h, 100, 4)
		"knownshut":
			board(h, 3, 20)
		"knownlost":
			for i in range(40, 60):
				board(h, i, 0)
				for _k in 12:
					if not h.over:
						if Box.waiting(h.box):
							for n in Rules.plates(Rules.ways(h.box["size"], h.up, Box.total(h.box))[0]):
								h.on_plate(n)
						if not h.over:
							h.on_go(2)
				if h.up > 0:
					break
		"knownback":
			_state(h, "knownlost")
			h.on_undo()
			h.on_hint()
		"games":
			h.sheets.open_games()
		"dial":
			h.sheets.open_dial()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()


static func stage_quiet(h, s: int) -> void:
	h.mode = "alone"
	h.data["mode"] = "alone"
	h.data["alone"]["9"] = Box.open(9, s)
	h.data["size"] = 9
	h._enter()
