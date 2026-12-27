extends SceneTree
## The "?" help sheet in both games: the round Help button (44 px or larger, named "Help") opens the
## HelpSheet; it shows at least eight key rows that explain the marks on the board; Close hides it
## and gives the focus back to the Help button. After a hint, Why? explains that hint.

const Games = preload("res://scripts/games.gd")
const NO_HINT := "No hint used yet."
const MIN_KEY_ROWS := 8
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _button_named(parent: Node, name_text: String) -> Button:
	for node in parent.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.accessibility_name == name_text:
			return b
	return null


func _help_sheet(scene: Node) -> Control:
	return scene.sheet_layer.find_child("HelpSheet", true, false) as Control


func _key_rows(scene: Node, sheet: Control) -> int:
	var rows := 0
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet != null and sheet.is_ancestor_of(node):
			rows += 1
	return rows


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)

	var help: Button = scene.help_btn
	expect(help != null and help.is_inside_tree(), "the header has a Help button")
	expect(help.text == "?" and help.accessibility_name == "Help", "Help is the ? button named Help")
	expect(help.size.x >= 44 and help.size.y >= 44, "Help is at least 44 px (%dx%d)" % [int(help.size.x), int(help.size.y)])
	expect(_help_sheet(scene) == null, "the sheet starts closed")

	for id in Games.IDS:
		if scene.game_id != id:
			scene.change_game(id)
		await _settle(2)
		help.grab_focus()
		help.pressed.emit()
		await _settle(2)
		var sheet := _help_sheet(scene)
		expect(sheet != null and sheet.is_visible_in_tree(), "%s: Help opens the sheet" % id)
		expect(scene.sheets.page == "help", "%s: the open sheet is the help sheet" % id)
		expect(_key_rows(scene, sheet) >= MIN_KEY_ROWS, "%s: the key has at least %d rows (%d)" % [id, MIN_KEY_ROWS, _key_rows(scene, sheet)])
		var why: Label = sheet.find_child("WhyLabel", true, false) if sheet != null else null
		expect(why != null and why.text == NO_HINT, "%s: Why? says no hint is used yet" % id)
		var close := _button_named(sheet, "Close") if sheet != null else null
		expect(close != null, "%s: the sheet has a Close button" % id)
		if close != null:
			close.pressed.emit()
		await _settle(2)
		expect(_help_sheet(scene) == null and not scene.sheets.is_open(), "%s: Close hides the sheet" % id)
		expect(scene.sheet_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s: a closed sheet lets taps through" % id)
		expect(root.gui_get_focus_owner() == help, "%s: Close returns focus to Help" % id)

	# After a hint, Why? explains it.
	scene.level(0)
	scene.hint()
	help.pressed.emit()
	await _settle(2)
	var sheet := _help_sheet(scene)
	var why2: Label = sheet.find_child("WhyLabel", true, false) if sheet != null else null
	expect(why2 != null and why2.text != NO_HINT and why2.text.length() > 12, "Why? explains the last hint")
	var close2 := _button_named(sheet, "Close") if sheet != null else null
	expect(close2 != null, "the second sheet has a Close button")
	if close2 != null:
		close2.pressed.emit()
	await _settle(2)
	expect(_help_sheet(scene) == null and root.gui_get_focus_owner() == help, "a second close returns focus to Help")

	scene.queue_free()
	await _settle(1)
	_clean()
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
