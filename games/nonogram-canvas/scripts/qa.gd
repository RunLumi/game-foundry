extends RefCounted
## Puts the game into a known state for captures: "board131" (empty), "mid131" (part of it painted),
## "stroke131" (a finger is painting), "solved131", "hint131" (after a few hints, the next is shown),
## "wrong131", "close227" (close up), "pictures", "shelf1", "mural0", "wall", "daily", "menu", "help",
## "language". Numbers count all boards from 1. A locale may come first, as in "de+mid131"; "large+" and
## "contrast+" switch settings on, "done24+" marks boards as done, "panels8+" panels of every mural, "week+" solves tiles of past days.

const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/display.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Rules = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const Days = preload("res://scripts/days.gd")
const Hints = preload("res://scripts/hints.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		if part == "large":
			Display.set_large_text(true)
		elif part == "contrast":
			Display.set_high_contrast(true)
		elif part == "week":
			for back in range(34, 0, -1):
				if back % 9 != 4:
					Daily.record_solve(Days.shifted(Daily.today(), -back))
					g.days["done"].append(Days.shifted(Daily.today(), -back))
		elif part.begins_with("panels"):
			for mural in Boards.mural_count():
				for k in int(part.trim_prefix("panels")):
					Milestones.record(str(Boards.mural_first(mural) + k), Boards.COUNT)
		elif part.begins_with("done"):
			for shelf in 4:
				var most: int = mini(int(part.trim_prefix("done")), Boards.SIZES[shelf])
				for k in most:
					Milestones.record(str(Boards.first_of(shelf) + k), Boards.COUNT)
		else:
			g.set_language(part)
	g.relocalize()
	var last := parts[parts.size() - 1]
	var word := last.rstrip("0123456789")
	var number := int(last.trim_prefix(word))
	match word:
		"daily":
			g.open_tile(Daily.today())
		"menu":
			g.sheets.open_menu()
		"help":
			g.sheets.open_help(g.help_button)
		"language":
			g.sheets.open_language()
		"pictures":
			g.sheets.open_pictures(g.board_button)
		"shelf":
			g.sheets.open_shelf(number, g.board_button)
		"mural":
			g.sheets.open_mural(number, g.board_button)
		"wall":
			g.sheets.open_wall(g.board_button)
		_:
			_board(g, word, number - 1)


static func _board(g: Control, word: String, index: int) -> void:
	g.open_board(index)
	var board: Dictionary = g.board
	var n: int = board["n"]
	var marks := Rules.blank(board)
	if word in ["close", "whole"]:
		g.close_choice = 1 if word == "close" else 0
		g._settle_close_up()
	if word in ["mid", "stroke", "close", "whole", "hint", "wrong"]:
		var steps := n * 2 if word != "hint" else n
		while steps > 0:
			var hint := Hints.next_hint(board, marks)
			if hint["kind"] != "reveal" or Rules.lines_done(board, marks) > n:
				break
			for c in hint["cells"]:
				marks[c] = hint["value"]
			steps -= 1
	if word == "solved":
		marks = board["answer"].duplicate()
	if word == "wrong":
		for c in range(0, n * n, n + 2):
			if marks[c] == 0 and board["answer"][c] == 0:
				marks[c] = Rules.PAINT
	g._replace(marks)
	if word in ["hint", "wrong"]:
		g._hint()
	if word == "stroke":
		var open := range(n * n).filter(func(c: int) -> bool: return marks[c] == 0 and board["answer"][c] == 1)
		if not open.is_empty():
			g.easel._holding = "paint"
			g.easel.at_cell = open[0]
			g.press(open[0])
