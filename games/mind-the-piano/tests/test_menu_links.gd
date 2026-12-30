extends SceneTree
## The menu (scripts/sheets.gd, rooms_sheet.gd): it holds every control the brief names, exactly one
## ReduceMotionToggle; the store links open the privacy policy and support; the look switches change the
## look and keep the room and its moves; Android's Back closes the sheet on top and goes back one step
## (the list of rooms and the languages to the menu, the menu to the game), and returns false when no
## sheet is open. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["RoomsButton", "RestartButton", "ReduceMotionToggle", "Look_auto", "Look_day", "Look_dusk",
	"LanguageButton", "BackupCopy", "BackupRestore", "PrivacyButton", "SupportButton", "CloseButton"]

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


func _run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames(6)
	scene.instant = true
	scene.sheets.open_url = func(address: String) -> void: opened.append(address)
	scene.sheets.open_menu()
	await _frames(4)
	var menu: Node = scene.sheet_layer.find_child("MenuSheet", true, false)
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
	await test_look_keeps_game(scene)
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A look change keeps the room and the moves played in it.
func test_look_keeps_game(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.open_room(20, true)
	var moved := false
	for p in scene.pos.size():
		var reach := R.reach(scene.room, scene.pos, p)
		if reach.size() > 0:
			scene.move(p, reach[0])
			moved = true
			break
	expect(moved, "room 20 has a move before the look changes")
	var room_before: int = scene.room["i"]
	var moves_before: Array = scene.moves.duplicate(true)
	var pos_before: PackedInt32Array = scene.pos.duplicate()
	scene.sheets.open_menu()
	await _frames(3)
	_press(scene.sheet_layer.find_child("MenuSheet", true, false), "Look_dusk")
	await _frames(4)
	expect(scene.data["look"] == "dusk" and scene.pal == Palette.DUSK, "Dusk switches the look")
	expect(scene.room["i"] == room_before and scene.moves == moves_before and scene.pos == pos_before, "Dusk keeps the room and its moves")
	_press(scene.sheet_layer.find_child("MenuSheet", true, false), "Look_day")
	await _frames(4)
	expect(scene.data["look"] == "day" and scene.pal == Palette.DAY, "Day switches back")
	expect(scene.room["i"] == room_before and scene.moves == moves_before and scene.pos == pos_before, "Day keeps the room and its moves")
	scene.sheets.close_sheets()


## Android's Back, one step at a time.
func test_back(scene: Node) -> void:
	scene.sheets.open_menu()
	await _frames(3)
	scene.sheets.open_rooms()
	await _frames(3)
	expect(scene.sheets.back(), "Back from the list of rooms is taken")
	await _frames(3)
	expect(scene.sheet_layer.find_child("MenuSheet", true, false) != null and scene.sheets.open_name == "MenuSheet", "Back from the list of rooms returns to the menu")
	scene.sheets.open_languages()
	await _frames(3)
	expect(scene.sheets.back(), "Back from the languages is taken")
	await _frames(3)
	expect(scene.sheet_layer.find_child("MenuSheet", true, false) != null, "Back from the languages returns to the menu")
	expect(scene.sheets.back(), "Back from the menu is taken")
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "Back from the menu returns to the game")
	expect(not scene.sheets.back(), "Back with no sheet open is not taken")
