extends RefCounted
## Puts the game into a known state for captures: "level181" (as it starts), "mid181" (played by the
## guide up to a share), "most181", "hint181", "why181", "solved181", "books", "book1", "daily",
## "menu", "help", "plan181", "language". Numbers count all boards from 1. Words in front, joined by
## "+", set a language or "large", "contrast", "numbers", "picture", "both", as in "de+both+mid200".

const Display = preload("res://scripts/display.gd")
const Guide = preload("res://scripts/guide.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		match part:
			"large":
				Display.set_large_text(true)
			"contrast":
				Display.set_high_contrast(true)
			"numbers", "picture", "both":
				g.state = g.state.merged({"face": part}, true)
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
			g.sheets.open_books(g.boards_button)
		"book":
			g.sheets.open_book(number, g.boards_button)
		_:
			_board(g, maxi(1, number), word)


static func _board(g: Control, number: int, kind: String) -> void:
	g.open_board(number - 1)
	g.restart()
	match kind:
		"mid":
			play_on(g, 0.5)
		"most":
			play_on(g, 0.85)
		"hint", "why":
			play_on(g, 0.3)
			g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"plan":
			g.sheets.open_plan(g.plan)
		"solved":
			play_on(g, 1.0)


## Plays by the guide until `share` of its stages are done. No hints are counted.
static func play_on(g: Control, share: float) -> void:
	var stages := Guide.stages(g.tray["n"]).size()
	while true:
		var route := Guide.route(g.tray["n"], g.part["entries"], g.tray["goal"])
		if route.is_empty() or float(route["stage"]) / stages >= share and share < 1.0:
			return
		for cell in route["pushes"]:
			g.push(cell)
