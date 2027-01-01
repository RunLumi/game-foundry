extends SceneTree
## The menu (scripts/sheets.gd, games_sheet.gd): it holds every control of this game and exactly one
## ReduceMotionToggle; every known board can be opened from the games sheet; the store links open the privacy policy and support;
## the look switches keep the box; Android's Back steps back one sheet at a time. No test run may open a browser:
## the link opener is replaced here, and sheets.gd calls OS.shell_open only behind a "headless" guard.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["GamesButton", "ReduceMotionToggle",
	"FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle",
	"Look_auto", "Look_day", "Look_night", "LanguageButton", "BackupCopy", "BackupRestore", "PrivacyButton",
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
	await test_games(scene)
	await test_look_keeps_game(scene)
	_capture(scene)  # a look change builds a new Sheets
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## All games: every mode, size, part and board can be opened, and what was left is kept.
func test_games(scene: Node) -> void:
	scene.qa_mode("mid")
	var left: Dictionary = scene.box
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "GamesButton")
	await _frames(3)
	expect(scene.sheets.open_name == "GamesSheet", "the menu leads to all games")
	for p in 5:
		_press(scene.sheet_layer, "Part_%d" % p)
		await _frames(2)
		expect(scene.sheet_layer.find_child("BoardGrid", true, false).get_child_count() == 30, "part %d has thirty boards" % p)
		for k in 30:
			expect(not (scene.sheet_layer.find_child("Board_%d" % (p * 30 + k), true, false) as Button).disabled, "board %d is open" % (p * 30 + k))
	_press(scene.sheet_layer, "Board_141")
	await _frames(3)
	expect(scene.mode == "known" and scene.data["board"] == 141 and scene.sheet_layer.get_child_count() == 0, "a board opens and the sheet goes")
	for pair in [["Mode_two", "two", 9], ["Size_12", "two", 12], ["Mode_alone", "alone", 12], ["Size_10", "alone", 10], ["Size_9", "alone", 9]]:
		scene.sheets.open_games()
		await _frames(2)
		_press(scene.sheet_layer, pair[0])
		await _frames(2)
		expect(scene.mode == pair[1] and scene.box["size"] == pair[2], "%s opens %s with %d plates" % pair)
	expect(scene.box == left, "the box that was left is as it was")


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("chosen")
	var box: Dictionary = scene.box
	for look in ["night", "day", "auto"]:
		scene.sheets.open_menu()
		await _frames(2)
		_press(_menu(scene), "Look_" + look)
		await _frames(3)
		expect(scene.data["look"] == look and scene.box == box, "%s keeps the box" % look)
		expect(scene.sheets.open_name == "MenuSheet", "the menu is still open after %s" % look)
		scene.sheets.close_sheets()


## Android's Back: one sheet at a time, then it leaves.
func test_back(scene: Node) -> void:
	var left := []
	scene.quit_app = func() -> void: left.append(1)
	scene.sheets.open_languages()
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.open_name == "MenuSheet", "Back leads from the languages to the menu")
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheet_layer.get_child_count() == 0 and left.is_empty(), "then to the box")
	for name_ in ["open_games", "open_dial", "open_help"]:
		scene.sheets.call(name_)
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(scene.sheet_layer.get_child_count() == 0 and left.is_empty(), "Back closes %s" % name_)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left.size() == 1, "with no sheet open it leaves")
	await _frames(1)
