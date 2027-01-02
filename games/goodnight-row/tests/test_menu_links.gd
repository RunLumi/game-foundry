extends SceneTree
## The menu and the pages behind it (scripts/pages.gd, street_page.gd): the menu holds every control of this game
## and exactly one ReduceMotionToggle; the store links open the privacy policy and support; the language page lists
## all 36 languages, and choosing one builds the screen again and returns to the menu; the looks switch and keep the
## house; a backup is asked about before it replaces anything; Android's Back closes each page the way its own close
## button does; the row has a button for each of the 180 houses, named for a screen reader, and opens the one that
## is pressed. No test run may open a browser: the link opener is replaced here, and pages.gd calls OS.shell_open
## only behind a "headless" guard. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Houses = preload("res://scripts/houses.gd")
const Lights = preload("res://scripts/lights.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["HousesButton", "ReduceMotionToggle",
	"FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle",
	"Look_auto", "Look_day", "Look_dusk", "LanguageButton", "BackupCopy", "BackupRestore", "PrivacyButton",
	"SupportButton", "CloseButton"]

var checks := 0
var failures := 0
var opened: Array = []
var quits := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("menu test watchdog")
		quit(1))
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _find(scene: Node, n: String) -> Node:
	return scene.page_layer.find_child(n, true, false)


func _press(scene: Node, n: String) -> void:
	(_find(scene, n) as BaseButton).pressed.emit()


func _menu(scene: Node) -> Node:
	return _find(scene, "MenuPage")


## Every way out to the browser goes to `opened`, never to the system.
func _capture(scene: Node) -> void:
	var keep := func(address: String) -> void: opened.append(address)
	scene.pages.open_url = keep
	var stats := root.get_node_or_null("FoundryTelemetry")
	if stats != null:
		stats.open_url = keep


## Each OS.shell_open in pages.gd sits directly under a check that this is not a headless run.
func test_browser_guard() -> void:
	var calls := 0
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		var lines := FileAccess.get_file_as_string("res://scripts/" + file).split("\n")
		for i in lines.size():
			if not lines[i].get_slice("#", 0).contains("OS.shell_open"):
				continue
			calls += 1
			var above := lines[i - 1].strip_edges() if i > 0 else ""
			var guarded := above == 'if DisplayServer.get_name() != "headless":' and lines[i].begins_with("\t\t")
			expect(guarded and file == "pages.gd", "%s line %d calls OS.shell_open behind a headless guard" % [file, i + 1])
	expect(calls > 0, "pages.gd opens the store links with OS.shell_open")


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
	scene.quit_app = func() -> void: quits += 1
	_capture(scene)
	await test_menu(scene)
	test_browser_guard()
	await test_houses(scene)
	await test_look_keeps_game(scene)
	await test_languages(scene)
	await test_restore(scene)
	_capture(scene)  # a look or language change builds a new Pages
	await test_back(scene)
	expect(opened.size() == 2, "nothing else went to the browser (%s)" % str(opened))
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_menu(scene: Node) -> void:
	expect(scene.menu_btn.accessibility_name == "Menu" and scene.menu_btn.size.x >= 44.0 and scene.menu_btn.size.y >= 44.0, "the menu button is named and at least 44 pt")
	scene.menu_btn.pressed.emit()
	await _frames(4)
	var menu: Node = _menu(scene)
	expect(menu != null and scene.pages.open_name == "MenuPage" and scene.pages.is_open(), "the menu opens")
	for n in REQUIRED:
		var c := _find(scene, n) as BaseButton
		expect(c != null, "menu has %s" % n)
		if c == null:
			continue
		expect(c.is_visible_in_tree() and not c.disabled, "%s can be used" % n)
		expect(c.accessibility_name != "", "%s has a name for a screen reader" % n)
		expect(c.size.y >= 44.0 and c.size.x >= 44.0, "%s is at least 44 pt (%.0f x %.0f)" % [n, c.size.x, c.size.y])
	expect(scene.find_children("ReduceMotionToggle", "", true, false).size() == 1, "exactly one ReduceMotionToggle")
	expect(_find(scene, "NudgeToggle") == null, "no reminder switch in a build that cannot send one")
	var motion := _find(scene, "ReduceMotionToggle") as BaseButton
	motion.button_pressed = true
	expect(scene.motion.reduced_motion and Save.read()["reduced_motion"] == true, "Reduce motion is switched on and saved")
	motion.button_pressed = false
	expect(not scene.motion.reduced_motion and Save.read()["reduced_motion"] == false, "and off again")
	var policy := _find(scene, "PrivacyButton") as Button
	expect(policy.size.y >= 48.0, "the privacy link is at least 48 px high (%.0f)" % policy.size.y)
	expect(policy.accessibility_name == policy.text and policy.text == "Privacy policy", "the privacy link has an accessibility name")
	_press(scene, "PrivacyButton")
	_press(scene, "SupportButton")
	expect(opened == [Palette.PRIVACY_URL, Palette.SUPPORT_URL], "the store links open the privacy policy and support (%s)" % str(opened))
	expect(Palette.PRIVACY_URL == "https://runlumi.app/games/privacy/", "the privacy policy is the games' page")
	expect(Palette.SUPPORT_URL == "https://runlumi.app/games/about/", "support is the page with our address")
	expect(scene.pages.open_name == "MenuPage", "a link leaves the menu open")
	var hbar := false
	for sc in scene.page_layer.find_children("*", "ScrollContainer", true, false):
		hbar = hbar or (sc as ScrollContainer).get_h_scroll_bar().visible
	expect(not hbar, "the menu does not scroll sideways")
	_press(scene, "CloseButton")
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.menu_btn.has_focus(), "the cross closes the menu and gives focus back to its button")


## The row: every house has its button, whatever is done, and opens.
func test_houses(scene: Node) -> void:
	scene.qa_mode("mid")
	var was: int = scene.index
	scene.on_press(0)
	scene.pages.open_menu()
	await _frames(3)
	_press(scene, "HousesButton")
	await _frames(4)
	expect(scene.pages.open_name == "HousesPage" and _find(scene, "HousesPage") != null, "the menu leads to the row")
	expect(_find(scene, "HousesKey") != null, "the row says what its drawings mean")
	var here := 0
	var asleep := 0
	for i in Houses.count():
		var b := _find(scene, "House_%d" % i) as Button
		expect(b != null, "house %d has its button" % i)
		if b == null:
			continue
		var how := int(scene.data["done"].get(str(i), 0))
		asleep += 1 if how > 0 else 0
		expect(not b.disabled and b.size.x >= 44.0 and b.size.y >= 44.0, "house %d can be opened, with a target of 44 pt (%.0f x %.0f)" % [i, b.size.x, b.size.y])
		expect(b.accessibility_name == "%s %d, %s" % [Houses.STREETS[Houses.street_of(i)], Houses.number(i), Words.standing(how)], "house %d is named for a screen reader: %s" % [i, b.accessibility_name])
		expect(b.mask == Houses.all()[i]["mask"] and b.how == how and b.number == Houses.number(i), "house %d is drawn with its own outline and how it stands" % i)
		var kept: Array = scene.data["boards"].get(str(i), [0, 0])
		var now: int = Lights.lights(Houses.all()[i]["front"], Houses.all()[i]["start"], int(kept[0]))
		expect(b.index == i and b.lit == now, "house %d stands in the street with the windows lit that are lit now" % i)
		expect((how > 0) == (b.lit == 0), "house %d: dark when it sleeps and only then" % i)
		here += 1 if b.here else 0
		expect(b.here == (i == was), "house %d is %smarked as the open one" % [i, "" if i == was else "not "])
	expect(here == 1 and asleep > 10, "one house is the open one; some are asleep (%d)" % asleep)
	for s in Houses.STREETS.size():
		var head := _find(scene, "Street_%d" % s) as Label
		var done_here := 0
		for k in Houses.EACH:
			done_here += 1 if scene.data["done"].has(str(s * Houses.EACH + k)) else 0
		expect(head != null and head.text == "%s · %d / %d" % [Houses.STREETS[s], done_here, Houses.EACH], "street %d has its name and how many sleep: %s" % [s, head.text if head != null else ""])
		expect(head != null and (_find(scene, "House_%d" % (s * Houses.EACH)) as Control).get_parent().get_child_count() == Houses.EACH, "street %d has thirty houses" % s)
	expect((_find(scene, "House_1") as Button).accessibility_name.ends_with("asleep") or (_find(scene, "House_1") as Button).accessibility_name.ends_with("asleep, in the fewest presses"), "a sleeping house says so")
	expect((_find(scene, "House_%d" % was) as Button).accessibility_name.ends_with("lights on"), "the open house has its lights on")
	var before: Dictionary = scene.data["boards"].duplicate(true)
	_press(scene, "House_170")
	await _frames(3)
	expect(scene.index == 170 and scene.page_layer.get_child_count() == 0, "a house opens and the page goes")
	expect(scene.house_view.buttons.size() == int(Houses.all()[170]["front"]["n"]) and scene.sign_btn.text == "Station Road · 21", "with its own windows and its sign")
	expect(scene.data["boards"] == before and before.has(str(was)), "the house that was left keeps its pressed windows")
	expect(scene.sign_btn.has_focus(), "focus is on the street sign")
	scene.sign_btn.pressed.emit()
	await _frames(4)
	expect(scene.pages.open_name == "HousesPage" and (_find(scene, "House_170") as Button).here, "the street sign opens the row at the open house")
	expect((_find(scene, "House_170") as Button).has_focus(), "with focus on it")
	_press(scene, "House_%d" % was)
	await _frames(3)
	expect(scene.index == was and scene.pressed == before[str(was)][0] and scene.presses == before[str(was)][1], "and back: the first house is as it was left")
	_press_first_and_last(scene)


func _press_first_and_last(scene: Node) -> void:
	for i in [0, 179]:
		scene.pages.open_houses()
		_press(scene, "House_%d" % i)
		expect(scene.index == i and not scene.pages.is_open(), "house %d opens from the row" % i)


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("mid")
	scene.on_press(1)
	await _frames(2)
	var now := str([scene.index, scene.pressed, scene.presses, scene.lit])
	scene.pages.open_menu()
	await _frames(3)
	for look in ["dusk", "day", "auto"]:
		_press(scene, "Look_" + look)
		await _frames(4)
		var pal: Dictionary = Palette.DUSK if look == "dusk" else Palette.DAY  # a headless run has no dark mode
		expect(scene.data["look"] == look and scene.pal == pal and Save.read()["look"] == look, "Look_%s switches the look and saves it" % look)
		expect(scene.pages.open_name == "MenuPage", "Look_%s returns to the menu" % look)
		var chosen := _find(scene, "Look_" + look) as Button
		expect(chosen.accessibility_name == "%s, selected" % chosen.text, "Look_%s is marked as chosen: %s" % [look, chosen.accessibility_name])
		for other in ["dusk", "day", "auto"]:
			if other != look:
				expect(not (_find(scene, "Look_" + other) as Button).accessibility_name.contains("selected"), "Look_%s is not" % other)
		expect(chosen.has_focus(), "focus stays on Look_%s" % look)
		expect(str([scene.index, scene.pressed, scene.presses, scene.lit]) == now and scene.house_view.marks == scene.pressed, "%s keeps the house and its pressed windows" % look)
	scene.pages.close()


func test_languages(scene: Node) -> void:
	scene.pages.open_menu()
	await _frames(3)
	expect((_find(scene, "LanguageButton") as Button).text == "English", "the menu names the language: %s" % (_find(scene, "LanguageButton") as Button).text)
	_press(scene, "LanguageButton")
	await _frames(4)
	expect(scene.pages.open_name == "LanguagePage", "the language page opens")
	expect(I18n.LANGS.size() == 36, "36 languages (%d)" % I18n.LANGS.size())
	var listed: Array = scene.page_layer.find_children("Lang_*", "Button", true, false)
	expect(listed.size() == 36, "the page lists all 36 (%d)" % listed.size())
	for p in I18n.LANGS:
		var b := _find(scene, "Lang_" + p[0]) as Button
		expect(b != null and b.text == p[1] and b.size.y >= 44.0, "%s is listed under its own name" % p[0])
		if b != null:
			expect(b.accessibility_name == (p[1] if p[0] != "en" else "%s, selected" % p[1]), "%s: only the chosen one is marked (%s)" % [p[0], b.accessibility_name])
	expect(scene.page_layer.find_children("Lang_vi*", "", true, false).is_empty(), "no Vietnamese")
	expect((_find(scene, "Lang_en") as Button).has_focus(), "focus is on the chosen language")
	var state := str([scene.index, scene.pressed, scene.presses])
	var old_pages = scene.pages
	var old_view = scene.house_view
	_press(scene, "Lang_de")
	await _frames(4)
	expect(scene.data["lang"] == "de" and Save.read()["lang"] == "de", "choosing German saves it")
	expect(TranslationServer.get_locale() == "de", "and switches to it (%s)" % TranslationServer.get_locale())
	expect(scene.pages != old_pages and scene.house_view != old_view and is_instance_valid(scene.house_view), "the screen is built again")
	expect(scene.pages.open_name == "MenuPage" and _menu(scene) != null, "and the menu is back")
	var lang_button := _find(scene, "LanguageButton") as Button
	expect(lang_button.text == "Deutsch" and lang_button.has_focus(), "with the language named and in focus: %s" % lang_button.text)
	expect(str([scene.index, scene.pressed, scene.presses]) == state and scene.house_view.buttons.size() == int(scene.house["front"]["n"]), "the house is as it was")
	expect(scene.find_children("ReduceMotionToggle", "", true, false).size() == 1 and scene.page_layer.get_child_count() == 2, "nothing of the old screen is left")
	_press(scene, "LanguageButton")
	await _frames(3)
	expect((_find(scene, "Lang_de") as Button).accessibility_name.contains("Deutsch") and (_find(scene, "Lang_de") as Button).accessibility_name != "Deutsch", "German is now the marked one")
	_press(scene, "Lang_en")
	await _frames(4)
	expect(scene.data["lang"] == "en" and TranslationServer.get_locale() == "en" and scene.pages.open_name == "MenuPage", "and back to English")
	_press(scene, "LanguageButton")
	await _frames(3)
	_press(scene, "CloseButton")
	await _frames(3)
	expect(scene.pages.open_name == "MenuPage" and (_find(scene, "LanguageButton") as Button).has_focus(), "the cross of the language page goes back to the menu")
	scene.pages.close()


## A backup replaces everything, so the game asks first.
func test_restore(scene: Node) -> void:
	scene.qa_mode("mid")
	scene.on_press(2)
	var there: int = scene.index
	var left_as := [scene.pressed, scene.presses]
	var backup := Save.backup(scene.data)
	scene.open_house(3)
	scene.pages.open_menu()
	await _frames(3)
	scene.pages.confirm_restore("this is not a backup")
	await _frames(2)
	expect(scene.pages.open_name == "MenuPage" and (_find(scene, "BackupLine") as Label).text == "No Goodnight Row backup on the clipboard.", "other text is refused, and the menu says so")
	scene.pages.confirm_restore(backup)
	await _frames(4)
	expect(scene.pages.open_name == "RestorePage" and _find(scene, "RestoreYes") != null, "a real backup asks before it replaces anything")
	expect(scene.index == 3, "nothing is replaced yet")
	_press(scene, "CloseButton")
	await _frames(3)
	expect(scene.pages.open_name == "MenuPage" and scene.index == 3 and (_find(scene, "BackupRestore") as Button).has_focus(), "the cross keeps the game and returns to the menu")
	scene.pages.confirm_restore(backup)
	await _frames(3)
	_press(scene, "RestoreYes")
	await _frames(3)
	expect(scene.index == there and [scene.pressed, scene.presses] == left_as and scene.presses == 3 and not scene.pages.is_open(), "Restore brings the backup's house back and closes the page")
	expect(Save.read()["house"] == there, "and it is saved")
	scene.quit_app = func() -> void: quits += 1


## Android's Back, one step at a time: the restore question and the languages go back to the menu, the menu, help
## and the row go back to the game, and with no page open Back saves and leaves.
func test_back(scene: Node) -> void:
	scene.pages.open_menu()
	await _frames(3)
	scene.pages.open_languages()
	await _frames(3)
	expect(scene.pages.back(), "Back from the languages is taken")
	await _frames(3)
	expect(_menu(scene) != null and scene.pages.open_name == "MenuPage", "Back from the languages returns to the menu")
	scene.pages.confirm_restore(Save.backup(scene.data))
	await _frames(3)
	expect(scene.pages.open_name == "RestorePage", "a valid backup asks before it replaces anything")
	expect(scene.pages.back(), "Back from the restore question is taken")
	await _frames(3)
	expect(_menu(scene) != null and scene.pages.open_name == "MenuPage", "Back from the restore question returns to the menu")
	expect(scene.pages.back(), "Back from the menu is taken")
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.menu_btn.has_focus(), "Back from the menu returns to the game, focus on the menu button")
	for pair in [["help", scene.help_btn], ["houses", scene.sign_btn]]:
		scene.qa_mode(pair[0])
		await _frames(3)
		expect(scene.pages.is_open(), "the %s page is open" % pair[0])
		expect(scene.pages.back(), "Back from the %s page is taken" % pair[0])
		await _frames(3)
		expect(scene.page_layer.get_child_count() == 0 and (pair[1] as Control).has_focus(), "Back from the %s page returns to the game and its button" % pair[0])
	expect(not scene.pages.back(), "Back with no page open is not taken")
	# The system's own Back: a page first, then out.
	scene.pages.open_menu()
	await _frames(3)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	expect(not scene.pages.is_open() and quits == 0, "the system's Back closes the open page and does not leave")
	scene.pages.open_menu()
	await _frames(3)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	expect(not scene.pages.is_open() and quits == 0, "a Back key that Android reports twice counts once")
	scene.on_press(0)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(quits == 1, "with no page open it leaves (%d)" % quits)
	expect(Save.read()["house"] == scene.index and Save.read()["boards"].has(str(scene.index)), "after saving the house")
