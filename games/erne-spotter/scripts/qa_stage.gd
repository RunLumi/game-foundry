extends RefCounted
## Sets the real screen up in a known state for captures (tools/qa_shot.gd calls main.qa_mode).
## Every state is reached by playing: letters go in through the same calls as the keys. The mode is
## a list joined by "+": night, bigtext, and one of first, mid, wrong, peek, done, guide, words,
## help, settings, late.

const Words = preload("res://scripts/words.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Display = preload("res://scripts/kit/display.gd")


static func run(app, mode: String) -> void:
	var parts := mode.split("+")
	app.instant = true
	app.motion.reduced_motion = true
	app.sheets._drop()
	Display.set_large_text(parts.has("bigtext"))
	var lang := OS.get_environment("QLANG")
	if lang != "":
		app.data["lang"] = lang
	app.data["look"] = "night" if parts.has("night") else "day"
	app.data["records"] = {}
	app.data["corner"] = 0
	app.data["board"] = {}
	if parts.has("first"):
		app.rebuild()
		app.next_corner()
		return
	_history(app, 40 if parts.has("late") or parts.has("guide") or parts.has("words") else 11)
	app.rebuild()
	app.next_corner()
	if parts.has("done"):
		_peek_one(app, 2)
		_solve(app, 99)
		return
	_solve(app, 2)
	if parts.has("wrong"):
		_type_wrong(app)
	elif parts.has("peek"):
		app.on_peek()
	else:
		_type_part(app)
	if parts.has("guide"):
		app.sheets.open_guide()
	elif parts.has("words"):
		app.sheets.open_habitat("wild")
	elif parts.has("help"):
		app.sheets.open_help()
	elif parts.has("settings"):
		app.sheets.open_settings()


## Corners already played, so the guide and the spacing have something to show.
static func _history(app, corners: int) -> void:
	var order := Words.first_meeting_order()
	var records: Dictionary = app.data["records"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for corner in range(1, corners + 1):
		for i in 6:
			var word: String = order[(corner * 5 + i) % order.size()]
			Spotter.record(records, word, Spotter.MISSED if rng.randf() < 0.2 else Spotter.CLEAN, corner)
	app.data["corner"] = corners


static func _solve(app, how_many: int) -> void:
	var solved := 0
	var guard := 0
	while solved < how_many and not app.corner.done() and guard < 40:
		guard += 1
		if app.corner.word()["found"]:
			app.on_step(1)
		var before: int = app.corner.found_count()
		var held: int = app.corner.active
		for cell in app.corner.words[held]["cells"]:
			if app.corner.words[held]["found"] or app.corner.done():
				break
			if not app.corner.cells[cell]["locked"]:
				app.corner.cursor = cell
				app.on_letter(app.corner.cells[cell]["answer"])
		if app.corner.found_count() > before:
			solved += 1


static func _peek_one(app, index: int) -> void:
	app.corner.select_word(index)
	app.on_peek()


## All but the last letter or two of the word in hand.
static func _type_part(app) -> void:
	if app.corner.word()["found"]:
		app.on_step(1)
	var cells: Array = app.corner.word()["cells"]
	var left := 2 if cells.size() > 3 else 1
	for i in cells.size() - left:
		var cell: Vector2i = cells[i]
		if not app.corner.cells[cell]["locked"]:
			app.corner.cursor = cell
			app.on_letter(app.corner.cells[cell]["answer"])
	app.corner.cursor = cells[cells.size() - left]
	app.refresh()


static func _type_wrong(app) -> void:
	if app.corner.word()["found"]:
		app.on_step(1)
	for cell in app.corner.word()["cells"]:
		if not app.corner.cells[cell]["locked"]:
			app.corner.cursor = cell
			var answer: String = app.corner.cells[cell]["answer"]
			app.on_letter("Q" if answer != "Q" else "J")
