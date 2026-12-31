extends RefCounted
## Puts the game into a known state for captures: "level112" (empty), "mid112" (half of the bridges),
## "begun112" (as in play), "solved112", "over112", "hint112", "why112", "buoy112", "books", "book3",
## "daily", "menu", "help", "language". Numbers count all boards from 1.
## A locale may come first, as in "de+mid112"; "large+", "contrast+" and "bare+" switch settings.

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
			"bare":
				g.set_show_dots(false)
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
		"mid", "begun", "hint", "why":
			play_on(g, 0.5)
			if kind in ["hint", "why"]:
				g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"buoy":
			while true:
				var step := Logic.next_step(g.level, g.state["entries"])
				if step.is_empty():
					break
				g.change(Logic.apply(g.state["entries"], step))
				if not step["limit"].is_empty():
					break
		"solved":
			g.change(g.solution)
		"over":
			play_on(g, 0.3)
			var entries: Array = g.state["entries"].duplicate()
			var states := Rules.island_states(g.level, entries)
			for e in entries.size():
				if entries[e] < 2 and Rules.in_the_way(g.level, entries, e) < 0 and states[g.level["edges"][e][0]] == "done":
					entries[e] += 1
					break
			g.change(entries)


## Plays by the reasons, as a person would, until a share of the islands is finished.
static func play_on(g: Control, share: float) -> void:
	var goal := ceili(g.level["nodes"].size() * share)
	while Rules.island_states(g.level, g.state["entries"]).count("done") < goal:
		var step := Logic.next_step(g.level, g.state["entries"])
		if step.is_empty():
			return
		g.change(Logic.apply(g.state["entries"], step))
