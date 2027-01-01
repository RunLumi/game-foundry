extends SceneTree
## The menu (scripts/sheets.gd, boards_sheet.gd): it holds every control of this game and exactly one
## ReduceMotionToggle; every board can be opened from the list of all boards; the store links open the privacy policy and support;
## the look switches keep the board; Android's Back steps back one sheet at a time. No test run may open a browser:
## the link opener is replaced here, and sheets.gd calls OS.shell_open only behind a "headless" guard.

const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["BoardsButton", "ReduceMotionToggle",
	"FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle",
	"Look_auto", "Look_day", "Look_dusk", "LanguageButton", "BackupCopy", "BackupRestore", "PrivacyButton",
	"SupportButton", "CloseButton"]

var checks := 0
var failures := 0
var opened: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("menu test watchdog")
		quit(1))
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _press(menu: Node, n: String) -> void:
	(menu.find_child(n, true, false) as BaseButton).pressed.emit()


func _menu(scene: Node) -> Node:
	return scene.sheet_layer.find_child("MenuSheet", true, false)


## Every way out to the browser goes to `opened`, never to the system.
func _capture(scene: Node) -> void:
	var keep := func(address: String) -> void: opened.append(address)
	scene.sheets.open_url = keep
	var stats := root.get_node_or_null("FoundryTelemetry")
	if stats != null:
		stats.open_url = keep


## Each OS.shell_open in sheets.gd sits directly under a check that this is not a headless run.
func test_browser_guard() -> void:
	var lines := FileAccess.get_file_as_string("res://scripts/sheets.gd").split("\n")
	var calls := 0
	for i in lines.size():
		if not lines[i].get_slice("#", 0).contains("OS.shell_open"):
			continue
		calls += 1
		var above := lines[i - 1].strip_edges() if i > 0 else ""
		var guarded := above == 'if DisplayServer.get_name() != "headless":' and lines[i].begins_with("\t\t")
		expect(guarded, "sheets.gd line %d calls OS.shell_open behind a headless guard" % (i + 1))
	expect(calls > 0, "sheets.gd opens the store links with OS.shell_open")


func _run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames(6)
	scene.instant = true
	_capture(scene)
	scene.sheets.open_menu()
	await _frames(4)
	var menu: Node = _menu(scene)
	expect(menu != null, "the menu opens")
	for n in REQUIRED:
		expect(menu.find_child(n, true, false) != null, "menu has %s" % n)
	expect(scene.find_children("ReduceMotionToggle", "", true, false).size() == 1, "exactly one ReduceMotionToggle")
	var policy := menu.find_child("PrivacyButton", true, false) as Button
	expect(policy.size.y >= 48.0, "the privacy link is at least 48 px high (%.0f)" % policy.size.y)
	expect(policy.accessibility_name == policy.text and policy.text != "", "the privacy link has an accessibility name")
	_press(menu, "PrivacyButton")
	_press(menu, "SupportButton")
	expect(opened == [Palette.PRIVACY_URL, Palette.SUPPORT_URL], "the store links open the privacy policy and support")
	test_browser_guard()
	expect(Palette.PRIVACY_URL == "https://runlumi.app/games/privacy/", "the privacy policy is the games' page")
	expect(Palette.SUPPORT_URL == "https://runlumi.app/games/about/", "support is the page with our address")
	await test_boards(scene)
	await test_look_keeps_game(scene)
	_capture(scene)  # a look change builds a new Sheets
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## All boards: every part and board can be opened, whatever is done.
func test_boards(scene: Node) -> void:
	scene.qa_mode("mid")
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "BoardsButton")
	await _frames(3)
	expect(scene.sheets.open_name == "BoardsSheet", "the menu leads to all boards")
	for p in 6:
		_press(scene.sheet_layer, "Part_%d" % p)
		await _frames(2)
		expect(scene.sheet_layer.find_child("BoardGrid", true, false).get_child_count() == 30, "part %d has thirty boards" % p)
		for k in 30:
			expect(not (scene.sheet_layer.find_child("Board_%d" % (p * 30 + k), true, false) as Button).disabled, "board %d is open" % (p * 30 + k))
	var left: int = scene.index
	var stood: Dictionary = scene.own.duplicate()
	var before: Dictionary = scene.data["boards"].duplicate(true)
	expect(before.has(str(left)) and Board.screens(stood) > 0, "screens stand on the board that is open")
	_press(scene.sheet_layer, "Board_170")
	await _frames(3)
	expect(scene.index == 170 and scene.sheet_layer.get_child_count() == 0, "a board opens and the sheet goes")
	expect(scene.own.is_empty() and not scene.marking and scene.past.is_empty(), "empty, with the screen tool and nothing to undo")
	# The save lists a board's squares in the order they were put down, so compare what stands there, not the lists.
	expect(scene.data["boards"].keys() == before.keys(), "the boards with something on them are the same")
	var was: Dictionary = Boards.all()[left]
	expect(Board.clean(was, Save.unpack(was, scene.data["boards"].get(str(left)))) == stood, "the board that was left keeps its screens")
	scene.sheets.open_boards()
	await _frames(3)
	_press(scene.sheet_layer, "Part_%d" % Boards.part_of(left))
	await _frames(3)
	_press(scene.sheet_layer, "Board_%d" % left)
	await _frames(3)
	expect(scene.index == left and scene.own == stood, "and shows them when it is opened again")


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("mid")
	await _frames(2)
	var now := str([scene.index, scene.own])
	scene.sheets.open_menu()
	await _frames(3)
	for look in ["dusk", "day"]:
		_press(_menu(scene), "Look_" + look)
		await _frames(4)
		var pal: Dictionary = Palette.DUSK if look == "dusk" else Palette.DAY
		expect(scene.data["look"] == look and scene.pal == pal, "Look_%s switches the look" % look)
		expect((_menu(scene).find_child("Look_" + look, true, false) as Button).icon != null, "Look_%s is ticked" % look)
		expect(str([scene.index, scene.own]) == now, "%s keeps the board and its screens" % look)
	scene.sheets.close_sheets()


## Android's Back, one step at a time: the restore sheet and the languages go back to the menu, the menu
## goes back to the game, and with no sheet open Back is not taken.
func test_back(scene: Node) -> void:
	scene.sheets.open_menu()
	await _frames(3)
	scene.sheets.open_languages()
	await _frames(3)
	expect(scene.sheets.back(), "Back from the languages is taken")
	await _frames(3)
	expect(_menu(scene) != null and scene.sheets.open_name == "MenuSheet", "Back from the languages returns to the menu")
	scene.sheets.confirm_restore(Save.backup(scene.data))
	await _frames(3)
	expect(scene.sheets.open_name == "RestoreSheet", "a valid backup asks before it replaces anything")
	expect(scene.sheets.back(), "Back from the restore question is taken")
	await _frames(3)
	expect(_menu(scene) != null and scene.sheets.open_name == "MenuSheet", "Back from the restore question returns to the menu")
	expect(scene.sheets.back(), "Back from the menu is taken")
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "Back from the menu returns to the game")
	for name in ["help", "boards"]:
		scene.qa_mode(name)
		await _frames(3)
		expect(scene.sheets.back(), "Back from the %s sheet is taken" % name)
		await _frames(3)
		expect(scene.sheet_layer.get_child_count() == 0, "Back from the %s sheet returns to the game" % name)
	expect(not scene.sheets.back(), "Back with no sheet open is not taken")
