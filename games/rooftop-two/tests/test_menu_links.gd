extends SceneTree
## The menu (scripts/sheets.gd, hand_sheet.gd): it holds every control of this game and exactly one
## ReduceMotionToggle; how well the others play, the house rules, the end of a
## match and the card settings are saved; a new match asks first; the store links open the privacy policy and support; the
## look switches keep the game; Android's Back steps back one sheet at a time. No test run may open a browser:
## the link opener is replaced here, and sheets.gd calls OS.shell_open only behind a "headless" guard.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["Level_easy", "Level_steady", "Level_sharp", "Rules_hk", "Rules_manila", "LocksToggle", "Target_15", "Target_30", "Target_60", "FourColorsToggle", "RestartButton", "ReduceMotionToggle",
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
	await test_choices(scene)
	await test_restart(scene)
	await test_look_keeps_game(scene)
	_capture(scene)  # a look change builds a new Sheets
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_choices(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("mid")
	scene.sheets.open_menu()
	await _frames(3)
	var before := str(scene.game.to_dict())
	for row in [["Level_", "level", ["easy", "sharp", "steady"]], ["Target_", "next_target", [15, 60, 30]], ["Rules_", "rules", ["manila", "hk"]]]:
		for v in row[2]:
			_press(_menu(scene), row[0] + str(v))
			await _frames(3)
			expect(scene.data[row[1]] == v and Save.read()[row[1]] == v, "%s%s is saved" % [row[0], str(v)])
			for w in row[2]:
				expect((_menu(scene).find_child(row[0] + str(w), true, false).icon != null) == (w == v), "only %s is ticked" % str(v))
	expect(str(scene.game.to_dict()) == before, "the hand on the table goes on as it is")
	var four := _menu(scene).find_child("FourColorsToggle", true, false) as CheckButton
	expect(not four.button_pressed, "two colours to begin with")
	four.button_pressed = true
	expect(scene.data["four_colors"] and Save.read()["four_colors"] and scene.Cards.ink(0) != scene.Cards.ink(3) and scene.Cards.ink(1) != scene.Cards.ink(2), "four colours for four suits")
	four.button_pressed = false
	(_menu(scene).find_child("LocksToggle", true, false) as CheckButton).button_pressed = true
	_press(_menu(scene), "Rules_manila")
	_press(_menu(scene), "Target_15")
	expect(scene.game.rules == "hk" and not scene.game.locks and scene.data["target"] == 30, "the hand and the match under way keep their rules")
	scene.sheets.close_sheets()
	scene.next_hand()
	expect(scene.game.rules == "manila" and scene.game.locks and scene.data["target"] == 30, "the next hand has the new ones")
	scene.new_match()
	expect(scene.data["target"] == 15 and scene.data["totals"] == [0, 0, 0, 0], "the next match is shorter and starts from nothing")


func test_restart(scene: Node) -> void:
	scene.qa_mode("mid")
	await _frames(2)
	var cards: int = scene.game.seed_value
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "RestartButton")
	await _frames(3)
	expect(scene.sheets.open_name == "RestartSheet" and scene.game.seed_value == cards, "New match asks first")
	expect(scene.sheets.back() and scene.sheets.open_name == "MenuSheet", "Back goes to the menu")
	var played: int = scene.data["played"]
	_press(_menu(scene), "RestartButton")
	_press(scene.sheet_layer, "RestartYes")
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0 and scene.game.seed_value != cards, "and then deals")
	expect(scene.data["played"] == played, "a match given up does not count")


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("hint")
	await _frames(2)
	var now := str([scene.game.to_dict(), scene.said, scene.picked])
	scene.sheets.open_menu()
	await _frames(3)
	for look in ["night", "day"]:
		_press(_menu(scene), "Look_" + look)
		await _frames(4)
		var pal: Dictionary = Palette.NIGHT if look == "night" else Palette.DAY
		expect(scene.data["look"] == look and scene.pal == pal, "Look_%s switches the look" % look)
		expect((_menu(scene).find_child("Look_" + look, true, false) as Button).icon != null, "Look_%s is ticked" % look)
		expect(str([scene.game.to_dict(), scene.said, scene.picked]) == now, "%s keeps the hand and the hint" % look)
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
	scene.qa_mode("end")
	for name in ["help", "score", "hand"]:
		if name == "help":
			scene.sheets.open_help()
		else:
			scene.sheets.open_hand() if name == "hand" else scene.sheets.open_score()
		await _frames(3)
		expect(scene.sheets.back(), "Back from the %s sheet is taken" % name)
		await _frames(3)
		expect(scene.sheet_layer.get_child_count() == 0, "Back from the %s sheet returns to the game" % name)
	expect(not scene.sheets.back(), "Back with no sheet open is not taken")
