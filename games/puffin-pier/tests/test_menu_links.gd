extends SceneTree
## The menu (scripts/sheets.gd, pier_sheet.gd): it holds every control the brief names and exactly one
## ReduceMotionToggle; each choice button changes the saved setting and is ticked afterwards; the store
## links open the privacy policy and support; the look switches keep the table and its game; One/Two
## players switches and keeps the one-player game for later; the pier sheet has 30 table buttons of at
## least 44 px, and pressing one opens that table; Android's Back steps back one sheet at a time and
## returns false with no sheet open. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const Pier = preload("res://scripts/pier.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["OnePlayer", "TwoPlayers", "RestartButton", "pace_calm", "pace_middle", "pace_brisk",
	"to_win_3", "to_win_5", "to_win_7", "help_near_0", "help_near_1", "help_near_2", "ReduceMotionToggle",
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
	scene.sheets.open_url = func(address: String) -> void: opened.append(address)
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
	await test_choices(scene)
	await test_players(scene)
	await test_look_keeps_game(scene)
	await test_pier(scene)
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Speed, goals to win and the helping hand: each press changes the saved setting, and the button for the
## chosen value is ticked when the menu opens again.
func test_choices(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.sheets.open_menu()
	await _frames(3)
	var choices := {"pace": ["calm", "middle", "brisk"], "to_win": [3, 5, 7], "help_near": [0, 1, 2]}
	for field in choices:
		for value in choices[field]:
			var name := "%s_%s" % [field, value]
			_press(_menu(scene), name)
			await _frames(3)
			expect(scene.data[field] == value, "%s sets the saved %s" % [name, field])
			for other in choices[field]:
				var b := _menu(scene).find_child("%s_%s" % [field, other], true, false) as Button
				expect(b != null and (b.icon != null) == (other == value), "%s is ticked only when chosen" % name)
	scene.data["pace"] = "middle"
	scene.data["to_win"] = 5
	scene.data["help_near"] = 0
	scene.sheets.close_sheets()


## One player or two: the switch changes the mode, and the one-player game waits for the player to come back.
func test_players(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("mid")
	await _frames(2)
	var table: int = scene.data["table"]
	var goals_before: Array = scene.sim.goals.duplicate()
	var ticks_before: int = scene.sim.ticks
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "TwoPlayers")
	await _frames(3)
	expect(scene.data["two"] == true and scene.two(), "TwoPlayers switches to two players")
	expect((scene.data["open"] as Dictionary).has("one%d" % table), "the one-player game is kept for later")
	scene.sheets.open_menu()
	await _frames(3)
	expect((_menu(scene).find_child("TwoPlayers", true, false) as Button).icon != null, "TwoPlayers is ticked in the two-player game")
	_press(_menu(scene), "OnePlayer")
	await _frames(3)
	expect(scene.data["two"] == false and not scene.two(), "OnePlayer switches back")
	expect(scene.sim.goals == goals_before and scene.sim.ticks == ticks_before, "the one-player game comes back as it was left")
	scene.sheets.close_sheets()


## A look change keeps the table and its game.
func test_look_keeps_game(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("mid")
	await _frames(2)
	var table_before: int = scene.data["table"]
	var goals_before: Array = scene.sim.goals.duplicate()
	var pack_before: Dictionary = scene.sim.pack()
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "Look_dusk")
	await _frames(4)
	expect(scene.data["look"] == "dusk" and scene.pal == Palette.DUSK, "Dusk switches the look")
	expect(scene.data["table"] == table_before and scene.sim.goals == goals_before and scene.sim.pack() == pack_before, "Dusk keeps the table and its game")
	_press(_menu(scene), "Look_day")
	await _frames(4)
	expect(scene.data["look"] == "day" and scene.pal == Palette.DAY, "Day switches back")
	expect(scene.data["table"] == table_before and scene.sim.goals == goals_before and scene.sim.pack() == pack_before, "Day keeps the table and its game")
	scene.sheets.close_sheets()


## The pier sheet: 30 table buttons, each big enough, and pressing one opens that table.
func test_pier(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.sheets.open_pier()
	await _frames(4)
	var pier: Node = scene.sheet_layer.find_child("PierSheet", true, false)
	expect(pier != null, "the pier sheet opens")
	var buttons := pier.find_children("Table_*", "Button", true, false) if pier != null else []
	expect(buttons.size() == Pier.count(), "the pier sheet has %d table buttons (%d)" % [Pier.count(), buttons.size()])
	for b in buttons:
		var btn := b as Button
		expect(btn.size.x >= 44.0 and btn.size.y >= 44.0, "%s is at least 44 px (%.0f x %.0f)" % [btn.name, btn.size.x, btn.size.y])
	var target := 17
	(pier.find_child("Table_%d" % target, true, false) as Button).pressed.emit()
	await _frames(4)
	expect(scene.data["table"] == target and scene.sheet_layer.get_child_count() == 0, "pressing a table on the pier opens it")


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
	expect(not scene.sheets.back(), "Back with no sheet open is not taken")
