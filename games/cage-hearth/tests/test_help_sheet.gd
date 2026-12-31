extends SceneTree
## The "?" key and the help sheet on the real scene: the key exists, is at least 44 pt and reads
## Help; it opens the sheet; every sign the page can show has a row with text; "Why?" shows the
## placeholder before a hint and the reason after one; Close, Escape and Back return to play with
## focus on the key; Tab never reaches the page while a sheet is open.
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Kiln = preload("res://scripts/kiln.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const PLACEHOLDER := "Press the light bulb first. Then the reason is here."
const WRITTEN := ["user://cage_hearth_v1.json", "user://cage_hearth_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: help sheet watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _key(scene: Node, node_name: String) -> Button:
	return scene.sheets.sheet_layer.find_child(node_name, true, false) as Button


func _rows(scene: Node) -> Array:
	var rows: Array = []
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if scene.sheets.sheet_layer.is_ancestor_of(node):
			rows.append(node)
	return rows


func _label_in(node: Node) -> String:
	for child in node.find_children("*", "Label", true, false):
		if (child as Label).text != "":
			return (child as Label).text
	return ""


func _check_key(scene: Node) -> void:
	var help: Button = scene.help_button
	expect(help.is_visible_in_tree(), "the ? key is on the page")
	expect(help.accessibility_name == I18n.t("Help"), "the ? key has the accessibility name Help")
	expect(help.size.x >= 44.0 and help.size.y >= 44.0, "the ? key is at least 44 x 44 pt (%dx%d)" % [int(help.size.x), int(help.size.y)])
	help.pressed.emit()
	expect(scene.sheets.is_open() and scene.sheets.page == "help", "the ? key opens the help sheet")


func _check_rows(scene: Node) -> void:
	var sample := Boards.unpack(HelpSheet.SAMPLE)
	expect(Rules.valid_level(sample["level"]) and Rules.complete(sample["level"], sample["solution"]), "the board in the rules is a true one")
	for picture in scene.sheets.sheet_layer.find_children("*", "Control", true, false):
		if picture.get_script() == Kiln:
			expect(not picture.has_faults(), "no picture in the rules shows a fault")
	var kinds: Array = []
	for row in _rows(scene):
		kinds.append(str(row.get_meta("kind")))
		expect(_label_in(row) != "", "the %s row has text" % row.get_meta("kind"))
	var expected: Array = []
	for entry in HelpSheet.SIGNS:
		expected.append(entry[0])
	expect(kinds.size() == expected.size(), "help has one row per sign the page can show (%d of %d)" % [kinds.size(), expected.size()])
	for kind in expected:
		expect(kinds.has(kind), "help has a row for %s" % kind)


func _why_text(scene: Node) -> String:
	var label := scene.sheets.sheet_layer.find_child("WhyLabel", true, false) as Label
	return label.text if label != null else "<missing>"


func _check_why(scene: Node) -> void:
	expect(_why_text(scene) == I18n.t(PLACEHOLDER), "Why? shows the placeholder before a hint")
	scene.sheets.close_all()
	scene.hint_button.pressed.emit()
	scene.sheets.open_help()
	expect(scene.why_text() != "", "a hint sets the reason for Why?")
	expect(_why_text(scene) == scene.why_text(), "Why? shows the reason after a hint")


func _check_exits(scene: Node) -> void:
	var focus_back: Callable = func() -> bool: return scene.get_viewport().gui_get_focus_owner() == scene.help_button
	scene.help_button.pressed.emit()
	_key(scene, "CloseKey").pressed.emit()
	await _settle(2)
	expect(not scene.sheets.is_open() and focus_back.call(), "Close returns to play with focus on the ? key")
	scene.help_button.pressed.emit()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await _settle(2)
	expect(not scene.sheets.is_open() and focus_back.call(), "Escape returns to play with focus on the ? key")
	scene.help_button.pressed.emit()
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle(2)
	expect(not scene.sheets.is_open() and focus_back.call(), "Back returns to play with focus on the ? key")


func _tab() -> void:
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await _settle(1)


func _check_tab(scene: Node) -> void:
	scene.sheets.open_help()
	await _settle(2)
	expect(scene.page_scroll.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED,
		"while a sheet is open the page cannot take focus")
	var strayed := 0
	for i in range(30):
		await _tab()
		var owner: Control = scene.get_viewport().gui_get_focus_owner()
		if owner != null and not scene.sheets.sheet_layer.is_ancestor_of(owner):
			strayed += 1
	expect(strayed == 0, "30 Tab presses with the sheet open never focus the page (%d)" % strayed)
	scene.sheets.close_all()
	await _settle(2)
	expect(scene.page_scroll.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED,
		"after the sheet closes the page takes focus again")


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	_check_key(scene)
	_check_rows(scene)
	scene.sheets.close_all()
	await _settle(2)
	scene.sheets.open_help()
	_check_why(scene)
	scene.sheets.close_all()
	await _settle(2)
	await _check_exits(scene)
	await _check_tab(scene)
	scene.sheets.close_all()
	scene.queue_free()
	await _settle(2)
	_clean()
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
