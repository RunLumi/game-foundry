extends SceneTree
## The real scene from first launch: fill a corner by pressing the keys on screen, peek, make a
## mistake, finish, read the list, start the next corner, leave in the middle and come back, and
## keep and restore the notebook. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0
var app


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for f in ["user://notebook.json", "user://notebook.json.tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _settle(6)


func _close() -> void:
	app.queue_free()
	await _settle(3)


func _key(name_: String) -> void:
	var b: Button = app.find_child(name_, true, false)
	expect(b != null, "there is a key %s" % name_)
	if b != null:
		b.pressed.emit()


## Types the rest of the word in hand with the on-screen keys.
func _solve_word() -> void:
	var w: Dictionary = app.corner.word()
	app.corner.cursor = w["cells"][0]
	for c in w["cells"]:
		if app.corner.words[app.corner.active]["found"]:
			return
		if not app.corner.cells[c]["locked"]:
			app.corner.cursor = c
			_key("Key_" + String(app.corner.cells[c]["answer"]))


func _solve_corner() -> void:
	var guard := 0
	while not app.corner.done() and guard < 20:
		guard += 1
		if app.corner.word()["found"]:
			app.on_step(1)
		_solve_word()


func _run() -> void:
	_clear()
	root.size = Vector2i(390, 844)
	await _open()
	expect(app.corner.words.size() >= 4, "a first corner is laid out (%d words)" % app.corner.words.size())
	expect(app.title_label.text == "Corner 1", "it says which corner: %s" % app.title_label.text)
	expect(app.meta_label.text == "Tap a square, then type the word the clue describes.", "the first corner says what to do")
	var first: String = app.corner.word()["word"]
	expect(app.clue_label.text == Words.clue(first), "the clue of the word in hand shows")
	expect(first == "ERNE", "the first corner opens on the word the game is named for (%s)" % first)
	expect(app.grid_view.buttons.size() == app.corner.cells.size(), "one button a square")

	# A wrong letter fill is marked, then put right.
	var answer: String = first
	var wrong := "Q" if not answer.ends_with("Q") else "J"
	for i in answer.length():
		var c: Vector2i = app.corner.word()["cells"][i]
		app.corner.cursor = c
		_key("Key_" + (wrong if i == answer.length() - 1 else answer[i]))
	expect(app.corner.shows_wrong() and app.meta_label.text == "Not quite. Change a letter.", "a wrong word says so: %s" % app.meta_label.text)
	_key("EraseKey")
	_key("Key_" + answer[answer.length() - 1])
	expect(app.corner.found_count() >= 1 and app.corner.words.any(func(w: Dictionary) -> bool: return w["word"] == first and w["found"]), "the word is found after the change")
	expect(app.meta_label.text.begins_with(first), "its note shows: %s" % app.meta_label.text)
	expect(app.last_word == first, "and is kept for Why?")
	expect(app.corner.word()["word"] != first, "the next word takes over")

	# A peek.
	var held: String = app.corner.word()["word"]
	_key("PeekKey")
	expect(app.last_word == held, "the peeked word is kept for Why?")
	expect(app.corner.words[app.corner.active]["peeked"] or app.corner.words.any(func(w: Dictionary) -> bool: return w["word"] == held and w["peeked"]), "and counts as helped")

	# Leaving in the middle keeps the corner.
	var before: Dictionary = app.corner.to_dict()
	await _close()
	await _open()
	expect(app.corner.to_dict() == before, "the half-filled corner comes back")
	expect(app.title_label.text == "Corner 1", "still corner 1")

	var words_here: Array = app.corner.words.map(func(w: Dictionary) -> String: return w["word"])
	_solve_corner()
	await _settle(2)
	expect(app.corner.done(), "every word typed")
	expect(app.sheets.kind == "done", "the list of the corner opens")
	expect(int(app.data["corner"]) == 1, "one corner counted")
	for w in words_here:
		expect(app.data["records"].has(w), "%s is filed" % w)
	expect(app.data["records"][first]["box"] == 0 and app.data["records"][held]["box"] == 0, "the wrong and the peeked word come back soon")
	var clean := words_here.filter(func(w: String) -> bool: return app.data["records"][w]["box"] == 1)
	expect(clean.size() >= 1, "words typed unaided climb")
	expect(app.data["board"].is_empty(), "no finished corner is kept as half done")
	expect(app.review.completions() == 1, "the review request counts the finished corner")
	# Keys do nothing under a sheet.
	var typed: Dictionary = app.corner.to_dict()
	_key("Key_A")
	expect(app.corner.to_dict() == typed, "keys are deaf under the list")

	# Quit on the list: the next launch starts corner 2.
	await _close()
	await _open()
	expect(app.title_label.text == "Corner 2" and not app.corner.done(), "a new corner after the finished one")
	var second: Array = app.corner.words.map(func(w: Dictionary) -> String: return w["word"])
	expect(second != words_here, "with other words")
	_solve_corner()
	await _settle(2)
	expect(app.sheets.kind == "done", "the list again")
	var next: Button = app.find_child("NextCorner", true, false)
	expect(next != null, "a button to go on")
	next.pressed.emit()
	await _settle(2)
	expect(not app.sheets.is_open() and app.title_label.text == "Corner 3" and not app.corner.done(), "corner 3")

	# Closing the list with the cross also goes on.
	_solve_corner()
	await _settle(2)
	(app.find_child("CloseButton", true, false) as Button).pressed.emit()
	await _settle(2)
	expect(not app.sheets.is_open() and app.title_label.text == "Corner 4" and not app.corner.done(), "corner 4 after the cross")

	# Physical keys.
	var w4: Dictionary = app.corner.word()
	var letter: String = app.corner.cells[w4["cells"][0]]["answer"]
	app.corner.cursor = w4["cells"][0]
	var press := InputEventKey.new()
	press.keycode = KEY_A + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(letter)
	press.pressed = true
	app._unhandled_key_input(press)
	expect(app.corner.cells[w4["cells"][0]]["typed"] == letter, "a keyboard letter goes in")

	# Backup and restore.
	var copy := Save.backup(app.data)
	var known: int = app.data["records"].size()
	_clear()
	await _close()
	await _open()
	expect(app.data["records"].is_empty() and app.title_label.text == "Corner 1", "a fresh notebook")
	expect(not app.adopt_backup("not a backup") and not app.adopt_backup("{\"kind\":\"other\"}"), "other text is refused")
	expect(app.adopt_backup(copy), "the backup is taken")
	await _settle(2)
	expect(app.data["records"].size() == known and int(app.data["corner"]) == 3 and app.title_label.text == "Corner 4", "words and corner restored (%d, %s)" % [app.data["records"].size(), app.title_label.text])
	var notes := Save.notes_text(app.data, ["Met", "Spotted", "Known"])
	expect(notes.split("\n").size() == known + 1 and notes.contains(first + ": " + Words.clue(first)), "field notes as text")

	# A night look and another language rebuild the screen and keep the corner.
	var board: Dictionary = app.corner.to_dict()
	app.data["look"] = "night"
	app.rebuild()
	await _settle(3)
	expect(app.corner.to_dict() == board and app.grid_view.buttons.size() == app.corner.cells.size(), "night keeps the corner")
	app.data["look"] = "day"
	app.rebuild()
	await _settle(3)
	await _close()
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
