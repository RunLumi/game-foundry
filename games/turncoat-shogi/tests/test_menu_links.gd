extends SceneTree
## The menu holds every control the brief names, exactly one ReduceMotionToggle, the store links
## open the right addresses, the look and face switches change the look and the drawing but keep the
## game, and a head start asks first when a game is in play. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")

const REQUIRED := ["NewGame", "SmallKnots", "Level_gentle", "Level_steady", "Level_sharp", "TwoPlayers",
	"Table_small", "Table_full", "Head_0", "Head_1", "Head_2", "Head_3",
	"Face_pictures", "Face_letters", "Face_japanese", "StitchesToggle", "ReduceMotionToggle",
	"Look_auto", "Look_day", "Look_dusk", "LanguageButton", "BackupCopy", "BackupRestore",
	"PrivacyButton", "SupportButton", "CloseButton"]

var checks := 0
var failures := 0
var opened: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _press(menu: Node, n: String) -> void:
	(menu.find_child(n, true, false) as BaseButton).pressed.emit()


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	scene.sheets.open_url = func(address: String) -> void: opened.append(address)
	scene.sheets.open_menu()
	for i in 4:
		await process_frame
	var menu: Node = scene.sheet_layer.find_child("MenuSheet", true, false)
	expect(menu != null, "the menu opens")
	for n in REQUIRED:
		expect(menu.find_child(n, true, false) != null, "menu has %s" % n)
	expect(scene.sheet_layer.find_children("ReduceMotionToggle", "", true, false).size() == 1, "exactly one ReduceMotionToggle")
	var policy := menu.find_child("PrivacyButton", true, false) as Button
	expect(policy.size.y >= 48.0, "the privacy link is at least 48 px high (%.0f)" % policy.size.y)
	expect(policy.accessibility_name == policy.text and policy.text != "", "the privacy link has an accessibility name")
	_press(menu, "PrivacyButton")
	_press(menu, "SupportButton")
	expect(opened == [Palette.PRIVACY_URL, Palette.SUPPORT_URL], "the store links open the privacy policy and support")
	_press(menu, "Look_dusk")
	for i in 4:
		await process_frame
	expect(scene.data["look"] == "dusk" and scene.pal == Palette.DUSK, "Dusk switches the look")
	_press(scene.sheet_layer.find_child("MenuSheet", true, false), "Look_day")
	for i in 4:
		await process_frame
	expect(scene.data["look"] == "day" and scene.pal == Palette.DAY, "Day switches back")
	_keeps_game(scene)
	for i in 4:
		await process_frame
	scene.queue_free()
	Save.write(Save.defaults())
	print("menu checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A face or stitch change keeps the moves played; a head start asks first in a game in play.
func _keeps_game(scene: Node) -> void:
	scene.new_game()
	scene.st = R.play(scene.st, R.legal_moves(scene.st)[0])
	scene.sheets.open_menu()
	var log_before: Array = (scene.st["log"] as Array).duplicate()
	var menu: Node = scene.sheet_layer.find_child("MenuSheet", true, false)
	_press(menu, "Face_letters")
	expect(scene.data["face"] == "letters", "Letters is kept as the face")
	expect((scene.st["log"] as Array) == log_before, "changing the face keeps the game")
	var stitches_before := bool(scene.data["stitches"])
	var toggle := scene.sheet_layer.find_child("StitchesToggle", true, false) as CheckButton
	toggle.button_pressed = not stitches_before
	expect(bool(scene.data["stitches"]) != stitches_before, "the stitches switch toggles")
	expect((scene.st["log"] as Array) == log_before, "changing the stitches keeps the game")
	_press(scene.sheet_layer.find_child("MenuSheet", true, false), "Head_1")
	expect(scene.sheet_layer.find_child("RestartSheet", true, false) != null, "a head start asks first in a game in play")
	scene.sheets.close_sheets()
