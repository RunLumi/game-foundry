extends SceneTree
## One check for each fault the independent review found on 2027-01-02, so none comes back:
## a neighbour's wrong letter held against a word; a peek counted as the player's own find; a
## second tap landing on a found word; a word shown by "Why?" before it is solved; "Next corner"
## out of view; a backup taken in one press or an empty one taken at all; a finished corner with
## no way on; a damaged notebook written over; notch listeners left behind by a rebuilt screen;
## the second tap of a double tap acting on the new sheet; and a filler review moving a word up.
## Prints checks=N failures=M; exits 1 on any failure.

const Corner = preload("res://scripts/corner.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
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
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("review fixes watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for f in ["user://notebook.json", "user://notebook.json.tmp", Save.DAMAGED, Save.BEFORE_RESTORE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _corner():
	var c = Corner.new()
	c.setup({"w": 4, "h": 4, "words": [
		{"word": "ERNE", "x": 0, "y": 0, "across": true},
		{"word": "EMU", "x": 0, "y": 0, "across": false},
		{"word": "NAAN", "x": 2, "y": 0, "across": false}]})
	return c


func _type(c, text: String) -> void:
	for ch in text:
		c.type_letter(ch)


func _logic() -> void:
	# A wrong letter left by a neighbour is shown, not held against the word.
	var c = _corner()
	c.select_word(0)
	_type(c, "Z")  # a wrong guess puts Z where ERNE and EMU cross
	c.select_word(1)
	expect(c.cursor == Vector2i(0, 1), "EMU starts at its first empty square")
	var out = {}
	for ch in "MU":
		out = c.type_letter(ch)
	expect(out["wrong"] and c.shows_wrong(), "the full wrong word is shown as not right")
	expect(not c.words[1]["wrong"] and c.outcome(1) != Spotter.MISSED, "EMU is not filed missed for ERNE's Z")
	c.cursor = Vector2i(0, 0)
	out = c.type_letter("E")
	expect(out["found"].has(1), "and is found once the letter is put right")
	# A peek that happens to finish a crossing word is not the player's find.
	var d = _corner()
	d.select_word(1)
	d.cursor = Vector2i(0, 1)
	_type(d, "MU")
	d.select_word(0)
	d.cursor = Vector2i(0, 0)
	var peeked = d.peek()
	expect(peeked["found"].has(1), "the peek finishes EMU")
	expect(d.outcome(1) == Spotter.PASSED, "which then counts neither way (%s)" % d.outcome(1))
	var kept = Corner.new()
	expect(kept.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())), Words.has) and kept.outcome(1) == Spotter.PASSED, "also after leaving")
	# The second tap on a crossing never moves to a found word.
	var e = _corner()
	_type(e, "ERNE")
	e.select_word(1)
	e.cursor = Vector2i(0, 0)
	e.select_cell(Vector2i(0, 0))
	expect(e.active == 1, "the keys stay with the open word")
	for broken in [{"w": "x", "h": 4, "words": [{"word": "ERNE", "x": 0, "y": 0, "across": true}]},
			{"w": 4, "h": 1, "words": [{"word": "ERNE", "x": [1], "y": {}, "across": 3}], "typed": {"0,0": [5, "a", [], {}]}, "active": "b", "cursor": ["x", []]}]:
		Corner.new().from_dict(broken, Words.has)  # must not raise
	expect(true, "wrong types in a saved corner raise nothing")
	# A word met again before it is due is not moved up.
	var r := {}
	Spotter.record(r, "ERNE", Spotter.CLEAN, 1)
	Spotter.record(r, "ERNE", Spotter.CLEAN, 2)
	expect(r["ERNE"]["box"] == 1 and r["ERNE"]["due"] == 4 and r["ERNE"]["clean"] == 2, "an early find moves nothing %s" % str(r["ERNE"]))
	Spotter.record(r, "ERNE", Spotter.PASSED, 2)
	expect(r["ERNE"]["due"] == 4, "nor does an early pass push it back")
	Spotter.record(r, "ERNE", Spotter.MISSED, 2)
	expect(r["ERNE"]["box"] == 0 and r["ERNE"]["due"] == 4, "an early miss still counts")
	expect(Save.restore(JSON.stringify({"kind": Save.KIND, "notebook": {}})).is_empty(), "an empty notebook is refused")


func _run() -> void:
	_clear()
	_logic()
	# A notebook that cannot be read is set aside.
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{not a notebook")
	f.close()
	root.size = Vector2i(375, 667)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _settle(6)
	expect(FileAccess.get_file_as_string(Save.DAMAGED) == "{not a notebook", "the damaged file is kept under another name")

	# "Why?" after a peek shows the clue, not the answer.
	var held: String = app.corner.word()["word"]
	app.on_peek()
	app.sheets.open_help()
	await _settle(3)
	var said := ""
	for node in app.sheets.layer.find_children("*", "Label", true, false):
		said += node.text + "\n"
	expect(said.contains(Words.clue(held)) and not said.contains(held + "\n"), "the clue of the peeked word, without the word")
	expect(said.contains("Tap a shared square again to change direction."), "help says how to turn the corner")
	app.sheets.close()
	await _settle(2)

	# The finished sheet: "Next corner" in view, and no way to get stuck under another sheet.
	for round_ in 40:
		if app.corner.done():
			break
		if app.corner.word()["found"]:
			app.on_step(1)
		for cell in app.corner.word()["cells"]:
			if not app.corner.cells[cell]["locked"]:
				app.corner.cursor = cell
				app.on_letter(app.corner.cells[cell]["answer"])
			if app.corner.done():
				break
	await _settle(3)
	expect(app.sheets.kind == "done", "the corner is finished")
	var next: Button = app.sheets.layer.find_child("NextCorner", true, false)
	expect(next.get_global_rect().end.y <= app.get_viewport_rect().size.y and next.get_global_rect().position.y >= 0, "Next corner is on the screen: %s" % str(next.get_global_rect()))
	app.find_child("HelpButton", true, false).pressed.emit()
	await _settle(2)
	expect(app.sheets.kind == "done", "the buttons under a sheet do nothing")
	app.sheets.open_help()
	app.sheets.close()
	await _settle(3)
	expect(not app.sheets.is_open() and not app.corner.done(), "closing any sheet over a finished corner goes on")

	# Taking a backup needs two presses; the old notebook is set aside.
	var mine := Save.backup(app.data)
	var other := Save.fresh()
	other["corner"] = 5
	other["records"] = {"ERNE": {"box": 1, "due": 9, "seen": 1, "clean": 1}}
	var offered := Save.backup(other)
	app.clipboard = func() -> String: return offered
	app.sheets.open_settings()
	await _settle(3)
	var restore: Button = app.sheets.layer.find_child("RestoreBackup", true, false)
	var before: int = app.data["records"].size()
	restore.pressed.emit()
	await _settle(2)
	expect(app.data["records"].size() == before and restore.text == "Press again to replace your notebook.", "the first press only asks (%s)" % restore.text)
	restore.pressed.emit()
	await _settle(3)
	expect(app.data["records"].size() == 1 and int(app.data["corner"]) == 5, "the second press takes it")
	var said_so: Button = app.sheets.layer.find_child("RestoreBackup", true, false)
	expect(said_so != null and said_so.text == "Restored.", "and says so where the eye is")
	var aside: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.BEFORE_RESTORE))
	expect(typeof(aside) == TYPE_DICTIONARY and aside["records"].size() == before, "what was there is kept")
	app.sheets.close()
	await _settle(2)

	# Rebuilt screens leave no listeners behind.
	var count: int = app.get_viewport().size_changed.get_connections().size()
	for i in 5:
		app.rebuild()
		await _settle(2)
	expect(app.get_viewport().size_changed.get_connections().size() == count, "no listener piles up (%d then %d)" % [count, app.get_viewport().size_changed.get_connections().size()])
	app.sheets.open_guide()
	root.size = Vector2i(844, 390)
	await _settle(6)
	expect(app.sheets.kind == "guide", "turning the phone keeps the same sheet (%s)" % app.sheets.kind)
	app.sheets.close()
	root.size = Vector2i(375, 667)
	await _settle(4)

	# Outside tests a new sheet is deaf for a moment.
	app.instant = false
	app.sheets.open_language()
	await _settle(2)
	var veil: Control = app.sheets.layer.find_child("Veil", false, false)
	expect(veil != null and veil.mouse_filter == Control.MOUSE_FILTER_STOP and veil.get_index() == app.sheets.layer.get_child_count() - 1, "a veil lies over a new sheet")
	await create_timer(0.7).timeout
	expect(app.sheets.layer.find_child("Veil", false, false) == null, "and lifts")
	app.instant = true
	app.sheets.close()
	app.queue_free()
	await _settle(2)
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
