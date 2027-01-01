extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with
## the game's own boards and moves.

const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Boards.count()), 0)


## Board `i` with the first `right` screens of its answer standing; some earlier boards count as done.
static func stage(h, i: int, right: int) -> void:
	h.sheets.close_sheets()
	var d := Save.defaults()
	for k in ["lang", "look", "reduced_motion"]:
		d[k] = h.data[k]
	for part in Boards.PARTS.size():
		for k in [22, 14, 9, 6, 3, 1][part]:
			d["done"][str(part * Boards.EACH + k)] = 1 if k % 7 == 5 else 2
	d["done"].erase(str(i))
	d["finished"] = d["done"].size()
	var board: Dictionary = Boards.all()[i]
	var own := {}
	for y in board["h"]:
		for x in board["w"]:
			if board["answer"].has(Vector2i(x, y)) and own.size() < right:
				own[Vector2i(x, y)] = Board.SCREEN
	var kept := Save.pack(board, own)
	if not kept.is_empty():
		d["boards"][str(i)] = kept
	d["board"] = i
	h.marking = false
	h._adopt(d)


## `n` screens, each where the hint stands it.
static func play(h, n: int) -> void:
	for _k in n:
		if h.solved:
			h.on_next()
			continue
		var before: Dictionary = h.own
		for _tap in 3:
			if h.own == before and not h.solved:
				h.on_hint()


## "day+mid" or "dusk+menu" sets the look first; "+bigtext" switches Larger text on; "board84", "board84m2" and
## "board84done" open a board by its place in the list, with some or all of its screens.
static func enter(h, mode: String) -> void:
	for part in mode.split("+"):
		if part in ["day", "dusk"]:
			h.data["look"] = part
			h.rebuild()
		elif part == "bigtext":
			Display.set_large_text(true)
			h.rebuild()
		elif part.begins_with("board") and part.length() > 5 and part[5].is_valid_int():
			var name := part.trim_prefix("board")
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
			stage(h, 65, 4)
		"big":  # the most squares there are
			stage(h, 178, 8)
		"marks":  # the player's own marks, and the mark tool
			stage(h, 40, 3)
			marks(h)
		"shut":  # a corner of floor that is cut off
			stage(h, 52, 0)
			shut(h)
		"over":  # a room with more screens than its number
			stage(h, 52, 0)
			over(h)
		"refused":  # a screen beside a screen
			stage(h, 40, 2)
			refused(h)
		"look":
			stage(h, 35, 2)
			h.on_hint()
		"why":
			stage(h, 35, 2)
			h.on_hint()
			h.on_hint()
		"take":
			stage(h, 52, 0)
			wrong(h)
			h.on_hint()
		"done":
			stage(h, 52, 99)
		"done1":
			stage(h, 5, 99)
		"boards":
			h.sheets.open_boards()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()


## Marks two squares that stay open in the answer, and leaves the mark tool chosen.
static func marks(h) -> void:
	h.marking = true
	var n := 0
	for y in h.board["h"]:
		for x in h.board["w"]:
			var sq := Vector2i(x, y)
			if n < 2 and not h.own.has(sq) and not h.board["answer"].has(sq) and not h.plain.has(sq):
				h.on_square(sq)
				n += 1
	h.render(false)


## Stands screens round the top left corner, so that it is shut in.
static func shut(h) -> void:
	h.on_square(Vector2i(1, 0))
	h.on_square(Vector2i(0, 1))


## Fills a numbered room past its number, if the board has a room where that can be done.
static func over(h) -> void:
	for r in h.board["rooms"].size():
		var n: int = h.board["rooms"][r]["n"]
		var picked: Array = []
		if n < 0:
			continue
		for sq in Board.squares_of(h.board, r):
			if picked.all(func(p: Vector2i) -> bool: return absi(p.x - sq.x) + absi(p.y - sq.y) != 1):
				picked.append(sq)
		if picked.size() > n:
			for k in n + 1:
				h.on_square(picked[k])
			return


## Taps a square beside a screen.
static func refused(h) -> void:
	for sq in h.own:
		if h.own[sq] == Board.SCREEN:
			for d in Board.STEP:
				if Board.inside(h.board, sq + d):
					h.on_square(sq + d)
					return


## Stands one screen where the answer has none.
static func wrong(h) -> void:
	for y in h.board["h"]:
		for x in h.board["w"]:
			var sq := Vector2i(x, y)
			if not h.board["answer"].has(sq) and Board.refusal(h.own, sq) == "":
				h.on_square(sq)
				return
