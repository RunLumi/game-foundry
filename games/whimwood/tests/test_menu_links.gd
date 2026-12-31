extends SceneTree
## The menu (scripts/sheets.gd, shelf_sheet.gd): it holds every control of this game and exactly one
## ReduceMotionToggle; each choice button changes the saved setting and is ticked afterwards; the lid
## switch counts at once; "Start this picture again" saws it afresh; the store links open the privacy
## policy and support; the look switches keep the picture and its set pieces; the shelf has a box of at
## least 44 px for every picture and opens it at the chosen size; Android's Back steps back one sheet at a
## time and returns false with no sheet open. No test run may open a browser: the link opener is replaced here,
## and sheets.gd calls OS.shell_open only behind a "headless" guard. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["under_none", "under_lines", "under_faint", "LidToggle", "RestartButton", "ReduceMotionToggle",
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
	expect(Palette.SUPPORT_URL == "https://runlumi.app/games/whimwood/", "support is Whimwood's page")
	await test_choices(scene)
	await test_restart(scene)
	await test_look_keeps_game(scene)
	_capture(scene)  # a look change builds a new Sheets
	await test_shelf(scene)
	await test_back(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Under the pieces and the lid: each press changes the saved setting at once, and the button for the
## chosen value is ticked.
func test_choices(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.sheets.open_menu()
	await _frames(3)
	var values := ["lines", "faint", "none"]
	for value in values:
		_press(_menu(scene), "under_" + value)
		await _frames(3)
		expect(scene.data["under"] == value and scene.board.under == value, "under_%s sets what is under the pieces" % value)
		for other in values:
			var b := _menu(scene).find_child("under_" + other, true, false) as Button
			expect(b != null and (b.icon != null) == (other == value), "under_%s is ticked only when chosen" % other)
	var lid := _menu(scene).find_child("LidToggle", true, false) as CheckButton
	expect(lid.button_pressed, "the lid starts with its picture")
	lid.button_pressed = false
	expect(scene.data["lid"] == false and scene.picture_btn.disabled, "LidToggle off: no picture to look at")
	lid.button_pressed = true
	expect(scene.data["lid"] == true and not scene.picture_btn.disabled, "LidToggle on brings it back")
	scene.sheets.close_sheets()


func _set_pieces(scene: Node) -> Array:
	var out: Array = scene.board.is_set.keys()
	out.sort()
	return out


## "Start this picture again" closes the menu and saws the same picture afresh.
func test_restart(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("mid")
	await _frames(2)
	var picture: String = scene.data["picture"]
	var size_name: String = scene.data["size"]
	scene.sheets.open_menu()
	await _frames(3)
	_press(_menu(scene), "RestartButton")
	await _frames(3)
	expect(scene.sheets.open_name == "RestartSheet" and scene.board.is_set.size() == 22, "RestartButton asks first")
	_press(scene.sheet_layer, "RestartYes")
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "and then closes the menu")
	expect(scene.data["picture"] == picture and scene.data["size"] == size_name, "the same picture at the same size")
	expect(scene.board.is_set.is_empty(), "every piece is loose again")


## A look change keeps the picture, its cut and its set pieces.
func test_look_keeps_game(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("mid")
	await _frames(2)
	var picture: String = scene.data["picture"]
	var cut := str(scene._cut)
	var placed := _set_pieces(scene)
	scene.sheets.open_menu()
	await _frames(3)
	for look in ["dusk", "day"]:
		_press(_menu(scene), "Look_" + look)
		await _frames(4)
		var pal: Dictionary = Palette.DUSK if look == "dusk" else Palette.DAY
		expect(scene.data["look"] == look and scene.pal == pal, "Look_%s switches the look" % look)
		expect((_menu(scene).find_child("Look_" + look, true, false) as Button).icon != null, "Look_%s is ticked" % look)
		expect(scene.data["picture"] == picture and str(scene._cut) == cut and _set_pieces(scene) == placed, "%s keeps the picture, its cut and its pieces" % look)
	scene.sheets.close_sheets()


func _shelf(scene: Node) -> Node:
	return scene.sheet_layer.find_child("ShelfSheet", true, false)


## The shelf: a box for every picture, three sizes, and pressing a box opens it at the shelf's size.
func test_shelf(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.sheets.open_shelf()
	await _frames(4)
	expect(_shelf(scene) != null, "the shelf opens")
	for size_name in Cut.ORDER:
		var s := _shelf(scene).find_child("size_" + size_name, true, false) as Button
		expect(s != null and s.size.x >= 44.0 and s.size.y >= 44.0, "size_%s is at least 44 px" % size_name)
	_press(_shelf(scene), "size_large")
	await _frames(4)
	var boxes := _shelf(scene).find_children("box_*", "Button", true, false)
	expect(boxes.size() == Gallery.count(), "the shelf has %d boxes (%d)" % [Gallery.count(), boxes.size()])
	for b in boxes:
		var btn := b as Button
		expect(btn.size.x >= 44.0 and btn.size.y >= 44.0, "%s is at least 44 px (%.0f x %.0f)" % [btn.name, btn.size.x, btn.size.y])
		expect(btn.accessibility_name != "", "%s has an accessibility name" % btn.name)
	_press(_shelf(scene), "box_3")
	await _frames(4)
	expect(scene.index() == 3 and scene.data["size"] == "large" and scene.sheet_layer.get_child_count() == 0, "pressing a box opens that picture")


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
	for name in ["help", "shelf"]:
		if name == "help":
			scene.sheets.open_help()
		else:
			scene.sheets.open_shelf()
		await _frames(3)
		expect(scene.sheets.back(), "Back from the %s sheet is taken" % name)
		await _frames(3)
		expect(scene.sheet_layer.get_child_count() == 0, "Back from the %s sheet returns to the game" % name)
	expect(not scene.sheets.back(), "Back with no sheet open is not taken")
