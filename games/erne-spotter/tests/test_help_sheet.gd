extends SceneTree
## The "?" button: on the play screen, at least 44 points, opens a sheet that shows how to play in
## three steps, names every mark, and explains the last word; closes with one tap back to the same
## corner. The play screen carries no rule text after the first corner has begun. The field guide
## never shows a word the player has not met. Prints checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("help test watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _texts(node: Node) -> Array:
	var out: Array = []
	for c in node.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree() and String(c.get("text")) != "":
			out.append(TranslationServer.translate(String(c.get("text"))))
	return out.map(func(t: Variant) -> String: return String(t))


func _clear() -> void:
	for f in ["user://notebook.json", "user://notebook.json.tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _run() -> void:
	_clear()
	root.size = Vector2i(390, 844)
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _settle(6)
	var help: Button = app.find_child("HelpButton", true, false)
	expect(help != null and help.is_visible_in_tree() and help.size.x >= 44 and help.size.y >= 44, "a ? button of 44 points on the play screen")
	expect(help.accessibility_name == "Help", "it is named Help (%s)" % help.accessibility_name)
	var before: Dictionary = app.corner.to_dict()
	help.pressed.emit()
	await _settle(3)
	expect(app.sheets.kind == "help", "it opens the help sheet")
	var said := "\n".join(_texts(app.sheets.layer))
	for step in ["Tap a square and type the word the clue describes.", "Stuck? The eye shows one letter.",
			"Words you needed help with come back sooner."]:
		expect(said.contains(step), "step: %s" % step)
	for mark in ["The next letter goes here", "Found", "Shown by a peek", "Not right yet"]:
		expect(said.contains(mark), "the key names: %s" % mark)
	expect(said.contains("Why?") and said.contains("Peek or find a word and its note shows here."), "Why? waits for a word")
	expect(said.contains("The words and clues are in English."), "it says the words are English")
	var close: Button = app.sheets.layer.find_child("CloseButton", true, false)
	expect(close.size.x >= 44 and close.size.y >= 44, "the cross is 44 points")
	close.pressed.emit()
	await _settle(3)
	expect(not app.sheets.is_open() and app.corner.to_dict() == before, "one tap returns to the same corner")

	# After a peek the sheet explains that word.
	var held: String = app.corner.word()["word"]
	app.on_peek()
	app.sheets.open_help()
	await _settle(3)
	said = "\n".join(_texts(app.sheets.layer))
	expect(said.contains(Words.clue(held)) and not said.contains(held + "\n"), "Why? shows the clue of the peeked word and keeps the answer back")
	app.sheets.close()
	await _settle(2)

	# Play screen text once the first letter is in: the corner's number, one line and one clue.
	var words_shown := _texts(app.frame).filter(func(t: String) -> bool: return t.length() > 1 and t != "?")
	expect(words_shown.size() <= 3, "at most three lines of text on the play screen: %s" % str(words_shown))
	expect(not "\n".join(words_shown).contains("Tap a square"), "no rule text after the first move")

	# The field guide keeps unmet words to itself.
	app.sheets.open_guide()
	await _settle(3)
	expect(app.sheets.kind == "guide", "the book opens the field guide")
	for key in Words.habitats():
		expect(app.sheets.layer.find_child("Habitat_" + key, true, false) != null, "habitat %s is listed" % key)
	app.sheets.open_habitat("wild")
	await _settle(3)
	said = "\n".join(_texts(app.sheets.layer))
	for word in Words.in_habitat("wild"):
		expect(not said.contains(Words.clue(word)), "an unmet word's clue is not shown: %s" % word)
	expect(said.contains("Not met yet"), "it says how many wait")
	app.sheets.back()
	await _settle(2)
	expect(app.sheets.kind == "guide", "Back goes to the guide")
	app.sheets.back()
	await _settle(2)
	expect(not app.sheets.is_open(), "and then to the corner")

	# Settings: two taps from play, with the switches and the privacy link.
	app.find_child("HelpButton", true, false).pressed.emit()
	await _settle(2)
	var tab: Button = null
	for b in app.sheets.layer.find_children("*", "Button", true, false):
		if b.text == "Settings":
			tab = b
	expect(tab != null, "a Settings tab on the help sheet")
	tab.pressed.emit()
	await _settle(3)
	expect(app.sheets.kind == "settings", "two taps from play to settings")
	for name_ in ["SoundToggle", "VibrationToggle", "MotionToggle", "LargeTextToggle", "HighContrastToggle", "NightToggle",
			"LanguageButton", "CopyBackup", "RestoreBackup", "CopyNotes", "PrivacyButton"]:
		expect(app.sheets.layer.find_child(name_, true, false) != null, "settings has %s" % name_)
	var motion_switch: CheckButton = app.sheets.layer.find_child("MotionToggle", true, false)
	motion_switch.button_pressed = true
	expect(app.motion.reduced_motion, "Reduce motion takes hold")
	var night: CheckButton = app.sheets.layer.find_child("NightToggle", true, false)
	night.button_pressed = true
	await _settle(3)
	expect(app.data["look"] == "night" and app.sheets.kind == "settings", "night colours stay on the settings sheet")
	expect(Display.contrast_failures(app, 4.5, 3.0).is_empty(), "night text is readable: %s" % str(Display.contrast_failures(app, 4.5, 3.0)))
	app.sheets.close()
	await _settle(3)
	expect(Display.contrast_failures(app, 4.5, 3.0).is_empty(), "the night corner is readable: %s" % str(Display.contrast_failures(app, 4.5, 3.0)))
	app.data["look"] = "day"
	app.rebuild()
	await _settle(3)
	app.motion.reduced_motion = false
	app.persist()
	# The same words with High contrast on every sheet.
	Display.set_high_contrast(true)
	app.refresh()
	for opening in [app.sheets.open_help, app.sheets.open_settings, app.sheets.open_guide, app.sheets.open_language]:
		opening.call()
		await _settle(3)
		var low := Display.contrast_failures(app.sheets.layer, 7.0, 7.0)
		expect(low.is_empty(), "High contrast on %s: %s" % [app.sheets.kind, str(low)])
	app.sheets.close()
	await _settle(2)
	Display.set_high_contrast(false)
	app.queue_free()
	await _settle(2)
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
