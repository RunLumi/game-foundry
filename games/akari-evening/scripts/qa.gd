extends RefCounted
## Puts the game into a known state for captures: "level12" (empty), "mid12" (half of the lamps),
## "solved12", "clash12", "hint12", "map12", "daily", "menu", "help", "why12", "language".
## A locale may come first, as in "de+mid12"; "large+" and "contrast+" switch those settings on.

const Progress = preload("res://scripts/progress.gd")
const Display = preload("res://scripts/display.gd")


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
		_:
			_journey(g, maxi(1, number), word)


static func _journey(g: Control, number: int, kind: String) -> void:
	g.state["unlocked"] = maxi(int(g.state["unlocked"]), number)
	g.open_board(number - 1)
	var lamps: Array = g.solution
	if kind in ["mid", "hint", "why"]:
		lamps = lamps.slice(0, ceili(lamps.size() * 0.5))
	if kind in ["level", "map"]:
		lamps = []
	for lamp in lamps:
		g._set_entry(lamp, 1)
	match kind:
		"clash":
			g._restart()
			var seen: int = g.lane.cells.size()
			for first in seen:
				if int(g.state["entries"][first]) != 0:
					continue
				for second in range(seen - 1, first, -1):
					if int(g.state["entries"][second]) == 0 and g.Rules.visible(first, second, g.Rules.wall_map(g.level), int(g.level["size"])) and second - first > 1:
						g._set_entry(first, 1)
						g._set_entry(second, 1)
						return
		"hint", "why":
			g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"map":
			g.sheets.open_map(g.street)
