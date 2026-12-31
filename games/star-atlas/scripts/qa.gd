extends RefCounted
## Puts the game into a known state for captures: "level112" (empty), "mid112" (half of the queens),
## "begun112" (crosses and queens as in play), "solved112", "clash112", "hint112", "why112",
## "books", "book3", "daily", "menu", "help", "language". Numbers count all boards from 1.
## A locale may come first, as in "de+mid112"; "large+", "contrast+" and "auto+" switch settings on.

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
			"auto":
				g.set_auto_cross(true)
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
	var queens: Array = g.solution
	match kind:
		"mid":
			for q in queens.slice(0, ceili(queens.size() * 0.5)):
				g._set_entry(q, 1)
		"solved":
			for q in queens:
				g._set_entry(q, 1)
		"clash":
			g._set_entry(queens[0], 1)
			g._set_entry(int(queens[0]) + int(g.level["size"]) * 2, 1)
		"begun", "hint", "why":
			play_on(g, 0.45)
			if kind != "begun":
				g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)


## Plays by the reasons, as a person would, until a share of the queens stands.
static func play_on(g: Control, share: float) -> void:
	var goal := ceili(int(g.level["size"]) * share)
	while Rules.stars(g.state["entries"]).size() < goal:
		var step := Logic.next_step(g.level, g.state["entries"])
		if step.is_empty():
			return
		g.change(step["cells"], step["value"])
