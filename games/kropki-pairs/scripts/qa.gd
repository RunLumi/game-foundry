extends RefCounted
## Puts the game into a known state for captures: "level300" (as it hangs at the start), "mid300"
## (half the beads in place, by the reasons), "pick300" (a bead chosen), "wrong300", "hint300",
## "why300", "solved300", "books", "book3", "daily", "menu", "help", "language". Numbers count all
## boards from 1. A locale may come first, as in "de+mid300"; "large+" and "contrast+" switch settings.

const Display = preload("res://scripts/display.gd")
const Logic = preload("res://scripts/logic.gd")
const Rules = preload("res://scripts/rules.gd")
const Says = preload("res://scripts/says.gd")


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
	match kind:
		"mid":
			play_on(g, 0.55)
		"most":
			play_on(g, 0.8)
		"pick":
			play_on(g, 0.5)
			g._tap(_loose(g))
		"wrong":
			for cell in g.solution.size():
				if not g.board.is_tied(cell):
					g.board.selected = cell
					if Says.fault(g, cell) != "":
						g._refresh()
						break
		"hint", "why":
			play_on(g, 0.35)
			for i in 2:
				if g._thought < g._thoughts.size() - 1 or g._thought < 0:
					g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"solved":
			solve(g)


## Swaps every bead into its place, the shortest way, as a player would.
static func solve(g: Control) -> void:
	for cell in g.solution.size():
		_put(g, cell, false)


static func _loose(g: Control) -> int:
	for cell in g.solution.size():
		if not g.board.is_tied(cell) and int(g.state["entries"][cell]) != int(g.solution[cell]):
			return cell
	return 0


static func _put(g: Control, cell: int, knot: bool) -> void:
	var n: int = g.level["size"]
	var row := cell - cell % n
	if int(g.state["entries"][cell]) != int(g.solution[cell]):
		g.swap(row + g.state["entries"].slice(row, row + n).find(g.solution[cell]), cell)
	if knot and not g.board.is_tied(cell) and not g.is_solved():
		g._tap(cell)
		g._tie()


## Plays by the reasons, as a person would, until a share of the beads is known.
static func play_on(g: Control, share: float) -> void:
	var known := Logic.known_of(g.level, g.state["entries"], g.state["knots"])
	while known.count(0) > known.size() * (1.0 - share):
		var steps := Logic.explain(g.level, known)
		if steps.is_empty():
			return
		known[steps[-1]["cell"]] = steps[-1]["value"]
		_put(g, steps[-1]["cell"], known.count(0) % 3 == 0)
