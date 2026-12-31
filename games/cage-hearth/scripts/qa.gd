extends RefCounted
## Puts the game into a known state for captures: "level300" (empty), "mid300" (half the numbers, by
## the reasons), "notes300", "sets300", "wrong300", "hint300", "why300", "solved300", "books",
## "book3", "daily", "menu", "help", "language". Numbers count all boards from 1.
## A locale may come first, as in "de+mid300"; "large+" and "contrast+" switch settings.

const Display = preload("res://scripts/display.gd")
const Logic = preload("res://scripts/logic.gd")
const Rules = preload("res://scripts/rules.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		match part:
			"large":
				Display.set_large_text(true)
			"contrast":
				Display.set_high_contrast(true)
			_:
				g.set_language(part)
	g.relocalize()
	var last := parts[parts.size() - 1]
	var word := last.rstrip("0123456789")
	var number := int(last.trim_prefix(word))
	match word:
		"daily":
			g.open_daily()
		"menu":
			g.sheets.open_menu()
		"help":
			g.sheets.open_help(g.help_button)
		"language":
			g.sheets.open_language()
		"books":
			g.sheets.open_books(g.trail)
		"book":
			g.sheets.open_book(number, g.trail)
		_:
			_board(g, maxi(1, number), word)


static func _board(g: Control, number: int, kind: String) -> void:
	g.open_board(number - 1)
	g._restart()
	g.noting = false
	match kind:
		"mid":
			play_on(g, 0.5)
		"sets":
			play_on(g, 0.35)
			g._choose(_open_square(g))
		"notes":
			play_on(g, 0.4)
			pencil(g)
			g._choose(_open_square(g))
		"wrong":
			play_on(g, 0.4)
			var cell := _open_square(g)
			var n: int = g.level["size"]
			for other in n * n:
				if Rules.same_line(cell, other, n) and int(g.state["entries"][other]) > 0:
					g._choose(cell)
					g.enter(int(g.state["entries"][other]))
					break
		"hint", "why":
			# the longest line of thought on the way
			var best: Array = []
			var most := 0
			while g.state["entries"].count(0) > 1:
				var steps := Logic.explain(g.level, g.state["entries"])
				if steps.is_empty():
					break
				if steps.size() > most:
					most = steps.size()
					best = g.state["entries"].duplicate()
				_put(g, steps[-1])
			g._restart()
			g.change(best, g.state["notes"])
			for i in mini(2, most):
				g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"solved":
			g.change(g.solution, Rules.blank(g.level))


static func _open_square(g: Control) -> int:
	var best := -1
	for cell in g.solution.size():
		if int(g.state["entries"][cell]) == 0 and g.level["cages"][g.kiln.cage_at(cell)]["cells"].size() > 1:
			if best < 0 or g.level["cages"][g.kiln.cage_at(cell)]["cells"].size() == 3:
				best = cell
	return best


static func _put(g: Control, place: Dictionary) -> void:
	var entries: Array = g.state["entries"].duplicate()
	entries[place["cell"]] = place["value"]
	g.change(entries, g.state["notes"])


## Plays by the reasons, as a person would, until a share of the squares is filled.
static func play_on(g: Control, share: float) -> void:
	while g.state["entries"].count(0) > g.solution.size() * (1.0 - share):
		var steps := Logic.explain(g.level, g.state["entries"])
		if steps.is_empty():
			return
		_put(g, steps[-1])


## Pencils in what rows, columns and the clue leave open, where that is little.
static func pencil(g: Control) -> void:
	var notes: Array = g.state["notes"].duplicate()
	var s := Logic._start(g.level, g.state["entries"])
	Logic._cut_by_clues(s)
	for cell in notes.size():
		if int(g.state["entries"][cell]) == 0 and Logic.count(s["cands"][cell]) <= 4:
			notes[cell] = s["cands"][cell]
	g.change(g.state["entries"], notes)
