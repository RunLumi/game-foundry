extends SceneTree
## The menu (scripts/sheets.gd, papers_sheet.gd): it holds every control of this game and exactly one
## ReduceMotionToggle; every paper can be opened from the papers sheet; the store links open the privacy policy and support;
## the look switches keep the page; Android's Back steps back one sheet at a time. No test run may open a browser:
## the link opener is replaced here, and sheets.gd calls OS.shell_open only behind a "headless" guard.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Papers = preload("res://scripts/papers.gd")

const REQUIRED := ["PapersButton", "AgainButton", "ReduceMotionToggle",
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
	expect(Palette.SUPPORT_URL == "https://runlumi.app/games/daily-fill-in/", "support is the game's own page")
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


## All papers: every set, size and paper can be opened, and what was left is kept.
func test_games(scene: Node) -> void:
	scene.qa_mode("medium")
	var id: String = scene.paper["id"]
	var left: Array = scene.placed.duplicate()
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "PapersButton")
	await _frames(3)
	expect(scene.sheets.open_name == "PapersSheet", "the menu leads to all papers")
	for s in Papers.SETS:
		_press(scene.sheet_layer, "Set_" + s[0])
		await _frames(1)
		for size in Papers.SIZES:
			_press(scene.sheet_layer, "Size_%d" % size)
			await _frames(1)
			for paper in Papers.book(s[0], size):
				var b := scene.sheet_layer.find_child("Paper_" + paper.replace(":", "_"), true, false) as Button
				expect(b != null and not b.disabled, "%s is open" % paper)
	_press(scene.sheet_layer, "Paper_pt_11_49")
	await _frames(3)
	expect(scene.paper["id"] == "pt:11:49" and scene.data["set"] == "pt" and scene.sheet_layer.get_child_count() == 0, "a paper opens and the sheet goes")
	scene.sheets.open_papers()
	await _frames(1)
	_press(scene.sheet_layer, "Set_en")
	await _frames(1)
	expect(scene.sheet_layer.find_child("TodayButton", true, false) != null, "today's paper is there")
	_press(scene.sheet_layer, "OlderButton")
	await _frames(1)
	expect(scene.sheet_layer.find_child("Paper_70", true, false) != null, "the first daily paper of 1 December 2026 can still be opened")
	scene.sheets.close_sheets()
	scene.open_paper(id)
	expect(scene.placed == left, "the paper that was left is as it was")


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("medium")
	var placed: Array = scene.placed.duplicate()
	for look in ["night", "day", "auto"]:
		scene.sheets.open_menu()
		await _frames(2)
		_press(_menu(scene), "Look_" + look)
		await _frames(3)
		expect(scene.data["look"] == look and scene.placed == placed, "%s keeps the page" % look)
		expect(scene.sheets.open_name == "MenuSheet", "the menu is still open after %s" % look)
		scene.sheets.close_sheets()
	scene.sheets.open_menu()
	_press(_menu(scene), "AgainButton")
	expect(scene.history.size() > 0 and scene.sheet_layer.get_child_count() == 0, "begin again closes the menu and can be undone")
	scene.undo()
	expect(scene.placed == placed, "undo brings the page back")


## Android's Back: one sheet at a time, then it leaves.
func test_back(scene: Node) -> void:
	var left := []
	scene.quit_app = func() -> void: left.append(1)
	scene.sheets.open_languages()
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheets.open_name == "MenuSheet", "Back leads from the languages to the menu")
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheet_layer.get_child_count() == 0 and left.is_empty(), "then to the page")
	for name_ in ["open_papers", "open_help"]:
		scene.sheets.call(name_)
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(scene.sheet_layer.get_child_count() == 0 and left.is_empty(), "Back closes %s" % name_)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left.size() == 1, "with no sheet open it leaves")
	await _frames(1)
