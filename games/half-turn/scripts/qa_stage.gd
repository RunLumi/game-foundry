extends RefCounted
## Puts the game into a known state for tests, tools/qa_shot.gd and the store pictures. Every state is reached with
## the game's own boards and moves.

const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	stage(h, posmod(seed_value, Boards.count()), 0)


## Board `i` with the paper of the first `right` pins of its answer in place; some earlier boards count as done.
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
	var own := Board.bare(board)
	for sq in board["answer"]:
		if board["answer"][sq] < right:
			own[sq] = board["answer"][sq]
	var kept := Save.pack(board, own)
	if not kept.is_empty():
		d["boards"][str(i)] = kept
	d["board"] = i
	h._adopt(d)


## `n` squares, each where the hint lays it.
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
## "board84done" open a board by its place in the list, with the paper of some or all of its pins.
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
			stage(h, 52, 4)
			_choose(h, 5)
		"big":  # the most squares there are
			stage(h, 178, 8)
			_choose(h, 9)
		"chosen":
			stage(h, 40, 2)
			_choose(h, 3)
		"away":  # a piece that has come away from its pin
			stage(h, 52, 0)
			away(h)
		"nopin":
			stage(h, 40, 0)
			h.on_square(_empty(h))
		"refused":  # a square whose twin has no room
			stage(h, 40, 0)
			refused(h)
		"look":
			stage(h, 52, 3)
			h.on_hint()
		"why":
			stage(h, 52, 3)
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


static func _choose(h, pin: int) -> void:
	h.chosen = mini(pin, h.board["pins"].size() - 1)
	h.render(false)


static func _empty(h) -> Vector2i:
	for y in h.board["h"]:
		for x in h.board["w"]:
			if not h.own.has(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Lays one pair of squares that does not touch its pin's paper, if the board has such a pair.
static func away(h) -> void:
	for pin in h.board["pins"].size():
		for y in h.board["h"]:
			for x in h.board["w"]:
				var sq := Vector2i(x, y)
				if h.own.has(sq) or Board.refusal(h.board, pin, sq) != "" or h.own.has(Board.twin(h.board, pin, sq)):
					continue
				var next := Board.with(h.board, h.own, pin, sq)
				if not Board.loose(h.board, next, pin).is_empty():
					h.chosen = pin
					h._change(next, sq)
					return


## Taps a square that the chosen pin cannot have.
static func refused(h) -> void:
	for pin in h.board["pins"].size():
		for y in h.board["h"]:
			for x in h.board["w"]:
				var sq := Vector2i(x, y)
				if not h.own.has(sq) and Board.refusal(h.board, pin, sq) != "":
					h.chosen = pin
					h.on_square(sq)
					return


## Lays one square on a paper it does not belong to.
static func wrong(h) -> void:
	for y in h.board["h"]:
		for x in h.board["w"]:
			var sq := Vector2i(x, y)
			if h.own.has(sq):
				continue
			for pin in h.board["pins"].size():
				if pin != h.board["answer"][sq] and Board.refusal(h.board, pin, sq) == "" and not h.own.has(Board.twin(h.board, pin, sq)):
					h.chosen = pin
					h.on_square(sq)
					return
