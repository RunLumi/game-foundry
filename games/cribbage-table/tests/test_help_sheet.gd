extends SceneTree
## "?" help sheet on the real scene: the round Help button (44 px or larger, in the header) opens
## the sheet; it shows the rules in three numbered steps, the list of what scores, and a key that
## explains the undo, hint, last hand, pegs, gold edge and faded marks. "Why?" says no hint is used
## yet, then explains the last hint. Close hides the sheet, puts focus back on "?" and lets taps
## through to the play again.
const MIN_PX := 44.0
const KEY_TEXTS := ["take back", "Lamp", "last hand", "Round pegs", "Gold edge", "Faded"]
const SCORE_LINES := ["Cards that add up to fifteen", "A pair, three or four of a kind",
	"A run of three or more, for each card", "Four or five cards of one suit", "The jack of the starter's suit",
	"A jack as the starter, for the dealer", "Exactly 31 in the play", "The last card before 31"]
const NO_HINT := "No hint used this hand yet."
## A fixed deal in which the player is to act, so hint() always has a move to explain.
const DEAL_SEED := 1
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://playtest_v1.json", "user://playtest_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _help_button(scene: Node) -> Button:
	for node in scene.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == "Help":
			return b
	return null


func _close_button(sheet: Node) -> Button:
	for node in sheet.find_children("*", "Button", true, false):
		if (node as Button).accessibility_name == "Close":
			return node as Button
	return null


func _label_texts(sheet: Node) -> Array[String]:
	var out: Array[String] = []
	for node in sheet.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	scene.next_seed = DEAL_SEED
	root.add_child(scene)
	await _settle(5)
	var help := _help_button(scene)
	expect(help != null, "the header has a Help button")
	if help == null:
		quit(1)
		return
	var scale := minf(float(root.size.x) / root.get_visible_rect().size.x, float(root.size.y) / root.get_visible_rect().size.y)
	var px := help.size * scale
	expect(px.x + 0.5 >= MIN_PX and px.y + 0.5 >= MIN_PX and help.text == "?", "Help is a round ? button of at least 44 px (%dx%d)" % [int(px.x), int(px.y)])
	expect(help.get_global_rect().position.y < root.get_visible_rect().size.y * 0.2, "Help sits in the header")
	expect(scene.sheets.help_sheet() == null, "the sheet starts closed")

	# Open with a tap on "?".
	help.grab_focus()
	help.pressed.emit()
	await _settle(2)
	var sheet: Control = scene.sheets.help_sheet()
	expect(sheet != null and sheet.is_visible_in_tree(), "Help opens the sheet")
	if sheet == null:
		quit(1)
		return
	var texts := _label_texts(sheet)
	# The step numbers are the large cranberry labels; the score values are ink, so they do not count.
	var steps: Array[String] = []
	for node in sheet.find_children("*", "Label", true, false):
		var l := node as Label
		if l.get_theme_color("font_color").is_equal_approx(Color("#A12F3F")) and l.text in ["1", "2", "3"]:
			steps.append(l.text)
	steps.sort()
	expect(str(steps) == str(["1", "2", "3"]), "the sheet has three numbered steps (%s)" % str(steps))
	expect(texts.has("How to play"), "the sheet is titled How to play")
	expect(texts.has("What scores"), "the sheet has the list of what scores")
	var scored := 0
	for line in SCORE_LINES:
		if texts.has(line):
			scored += 1
	expect(scored == SCORE_LINES.size(), "the list of what scores has all %d lines (%d)" % [SCORE_LINES.size(), scored])

	# The key explains every mark used in the table.
	var names: Array[String] = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(node):
			names.append(str((node as Control).accessibility_name))
	expect(names.size() == 7, "the key has one entry for each of the seven marks (%d)" % names.size())
	for wanted in KEY_TEXTS:
		var found := false
		for item in names:
			found = found or item.contains(wanted)
		expect(found, "the key explains: %s" % wanted)

	# Why? says that no hint is used yet.
	var why: Label = sheet.find_child("WhyLabel", true, false)
	expect(why != null and why.text == NO_HINT, "Why? says no hint is used yet")
	var close := _close_button(sheet)
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null, "Close hides the sheet")
	expect(scene.sheet_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a closed sheet lets taps through")
	expect(root.gui_get_focus_owner() == help, "Close returns focus to Help")
	expect(scene.phase == "discard" and scene.hands[0].size() == 6, "closing leaves the hand as it was")

	# After a hint, Why? explains it.
	expect(scene.my_turn(), "it is the player's turn to throw")
	scene.hint()
	expect(scene.hinted and scene.why_text != "", "a hint leaves a reason")
	help.pressed.emit()
	await _settle(2)
	sheet = scene.sheets.help_sheet()
	why = sheet.find_child("WhyLabel", true, false) if sheet != null else null
	expect(why != null and why.text != NO_HINT and why.text.length() > 12, "Why? explains the last hint: %s" % (why.text if why else ""))
	_close_button(sheet).pressed.emit()
	await _settle(2)
	expect(scene.sheets.help_sheet() == null and root.gui_get_focus_owner() == help, "a second close returns focus to Help")
	scene.queue_free()
	await _settle(1)
	_clean()
	print("test_help_sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
