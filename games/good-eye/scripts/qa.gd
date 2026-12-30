extends RefCounted
## Puts the game into a known state for captures: "level12", "aim12", "pass12", "miss12", "hint12",
## "map12", "practice", "practice1" (cut), "daily", "daily1", "eye", "menu", "help", "language".
## A locale may come first, as in "de+pass12", and "large+" switches Larger text on.

const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const EyeLog = preload("res://scripts/eye_log.gd")
const Display = preload("res://scripts/display.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		if part == "large":
			Display.set_large_text(true)
		else:
			g.set_language(part)
	g.relocalize()
	var last := parts[parts.size() - 1]
	var word := last.rstrip("0123456789")
	var digits := last.trim_prefix(word)
	match word:
		"level", "aim", "pass", "miss", "map", "hint":
			_journey(g, maxi(1, int(digits)), word)
		"practice", "daily":
			g._switch_mode(word)
			g.board.set_line(33.0, 0.02)
			if digits != "":
				g._cut_shape()
		"eye":
			_eye(g)
		"menu":
			g.sheets.open_menu()
		"help":
			g.sheets.open_help(g.help_button)
		"language":
			g.sheets.open_language()


static func _journey(g: Control, number: int, kind: String) -> void:
	for index in number - 1:
		g.state["level_best"][index] = 0.4
	g.open_level(number - 1)
	g.board.coach = false
	var best: Dictionary = Factory.reference_solution(number - 1)
	if kind not in ["level", "hint"]:
		g.board.set_line(float(best["angle"]) + (3.0 if kind == "aim" else 0.0), float(best["offset"]))
	if kind in ["pass", "miss"]:  # as far off as the target allows, or well outside it
		var wanted: float = Factory.level_target(number - 1) * (0.85 if kind == "pass" else 2.2)
		while absf(50.0 - float(g.board.measure()["percent_a"])) < wanted and g.board.offset < 0.25:
			g.board.move_line(0.0005)
		g._cut_shape()
	if kind == "hint":
		g.board.set_line(25.0, -0.05)
		g._hint()
	if kind == "map":
		g.sheets.open_map(g.strip)


static func _eye(g: Control) -> void:
	EyeLog.clear_all()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 44:
		var steep := i % 2 == 1
		var off := rng.randfn(1.9 if not steep else 0.1, 1.5)
		EyeLog.add(EyeLog.entry("qa-%d" % i, 50.0 + off, 80.0 if steep else 0.0))
	g.sheets.open_eye()
