extends RefCounted
## Puts the game into a known state for captures: "level191" (dark), "mid191" (half lit), "solved191",
## "lost191" (stuck), "barred191", "hint191", "wait191" (a hint that crosses lines out), "why191",
## "books", "book3", "daily", "menu", "help", "language". Numbers count all boards from 1.
## A locale may come first, as in "de+mid191"; "large+", "contrast+" and "warn+" switch settings on.

const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/display.gd")
const Hints = preload("res://scripts/hints.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Rules = preload("res://scripts/rules.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		match part:
			"large":
				Display.set_large_text(true)
			"contrast":
				Display.set_high_contrast(true)
			"warn":
				g.set_warn(true)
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
	var way: Array = g.level["path"]
	match kind:
		"mid":
			draw(g, way.slice(0, ceili(way.size() * 0.55)))
		"solved":
			draw(g, way)
		"lost":
			draw(g, stuck_path(g.level))
		"barred":
			draw(g, way.slice(0, 3))
			for dot in g.level["points"].size():
				if dot != way[1] and Rules.barred(g.level, Rules.left(g.level, way.slice(0, 3)), way[2], dot) != "" and dot != way[2]:
					g.reach(dot)
					return
		"hint":
			draw(g, way.slice(0, ceili(way.size() * 0.4)))
			g._hint()
		"wait", "why":
			for size in range(1, way.size()):
				if not Hints.next_hint(g.level, way.slice(0, size))["crossed"].is_empty():
					draw(g, way.slice(0, size))
					break
			g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)


static func draw(g: Control, dots: Array) -> void:
	for dot in dots:
		g.reach(dot)


## A path that runs into a dead end, [] when every way of this board works.
static func stuck_path(level: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for attempt in 400:
		var path := [Rules.starts(level).front()]
		while true:
			var ways := Rules.ways(level, Rules.left(level, path), path[-1])
			if ways.is_empty():
				break
			path.append(ways[rng.randi_range(0, ways.size() - 1)][1])
		if not Rules.complete(level, path):
			return path
	return []


## Marks boards as done for a picture of the books.
static func mark_done(count: int) -> void:
	for k in count:
		Milestones.record(str(Boards.START + k), Boards.COUNT)
