extends SceneTree
## The menu and the pages behind it (scripts/pages.gd, parish_page.gd): the menu holds every control of this game
## and exactly one ReduceMotionToggle; the store links open the privacy policy and support; the language page lists
## all 36 languages, and choosing one builds the screen again and returns to the menu; the looks switch and keep the
## road; a backup is asked about before it replaces anything; Android's Back closes each page the way its own close
## button does; the parish map has a plot for each of the 180 field maps, named for a screen reader, and opens the
## one that is pressed. No test run may open a browser: the link opener is replaced here, and pages.gd calls
## OS.shell_open only behind a "headless" guard. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Parish = preload("res://scripts/parish.gd")
const Clerk = preload("res://scripts/clerk.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const REQUIRED := ["Tab_ParishPage", "Tab_HelpPage", "Tab_MenuPage", "ReduceMotionToggle",
	"FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle",
	"Look_auto", "Look_day", "Look_night", "LanguageButton", "BackupCopy", "BackupRestore", "PrivacyButton",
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
	await test_parish(scene)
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
	# no menu button: "?" opens a sheet, and a tab of it leads to the settings (two taps)
	scene.help_btn.pressed.emit()
	await _frames(3)
	expect(scene.pages.open_name == "HelpPage", "? opens the help")
	for tab in ["Tab_ParishPage", "Tab_MenuPage", "Tab_HelpPage", "Tab_MenuPage"]:
		_press(scene, tab)
		await _frames(3)
		expect(scene.pages.open_name == tab.trim_prefix("Tab_"), "%s leads to its sheet" % tab)
		expect((_find(scene, tab) as Button).accessibility_name.ends_with(", selected"), "%s says that it is the open one" % tab)
	_press(scene, "Tab_MenuPage")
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
		expect(c.size.y >= 52.0 and c.size.x >= 52.0, "%s is at least 52 high, 44 pt on the smallest phone (%.0f x %.0f)" % [n, c.size.x, c.size.y])
	expect(scene.find_children("ReduceMotionToggle", "", true, false).size() == 1, "exactly one ReduceMotionToggle")
	expect(_find(scene, "NudgeToggle") == null, "no reminder switch in a build that cannot send one")
	var motion := _find(scene, "ReduceMotionToggle") as BaseButton
	motion.button_pressed = true
	expect(scene.motion.reduced_motion and Save.read()["reduced_motion"] == true, "Reduce motion is switched on and saved")
	motion.button_pressed = false
	expect(not scene.motion.reduced_motion and Save.read()["reduced_motion"] == false, "and off again")
	var policy := _find(scene, "PrivacyButton") as Button
	expect(policy.size.y >= 52.0, "the privacy link is at least 52 px high (%.0f)" % policy.size.y)
	for node in scene.page_layer.find_children("*", "BaseButton", true, false):
		if (node as Control).is_visible_in_tree():
			expect((node as Control).size.y >= 52.0 and (node as Control).size.x >= 52.0, "menu: %s is at least 52 by 52 (%.0f x %.0f)" % [node.name, (node as Control).size.x, (node as Control).size.y])
	# the chosen light has a tick, not its colour alone
	var ticked: Array = scene.page_layer.find_children("Look_*", "Button", true, false).filter(func(b: Button) -> bool: return b.get_meta("ticked", false))
	expect(ticked.size() == 1 and ticked[0].name == "Look_" + str(scene.data["look"]) and ticked[0].chosen, "exactly the chosen light is drawn with a tick")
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
	expect(scene.page_layer.get_child_count() == 0 and scene.help_btn.has_focus(), "the cross closes the menu and gives focus back to its button")


## The parish map: every field map has its plot, whatever is finished, and opens.
func test_parish(scene: Node) -> void:
	scene.qa_mode("mid")
	var was: int = scene.index
	var left_as: Array = scene.road.duplicate()
	scene.pages.open_menu()
	await _frames(3)
	_press(scene, "Tab_ParishPage")
	await _frames(4)
	expect(scene.pages.open_name == "ParishPage" and _find(scene, "ParishPage") != null, "the menu leads to the parish map")
	expect(_find(scene, "ParishKey") != null, "the parish map says what its marks mean")
	var here := 0
	var finished := 0
	for i in Parish.count():
		var b := _find(scene, "Plot_%d" % i) as Button
		expect(b != null, "map %d has its plot" % i)
		if b == null:
			continue
		finished += 1 if b.finished else 0
		expect(not b.disabled and b.size.x >= 44.0 and b.size.y >= 44.0, "map %d can be opened, with a target of 44 pt (%.0f x %.0f)" % [i, b.size.x, b.size.y])
		expect(b.accessibility_name == "%s %d, %s" % [Parish.PARISHES[Parish.parish_of(i)], Parish.number(i), Clerk.standing(b.finished, not b.road.is_empty())], "map %d is named for a screen reader: %s" % [i, b.accessibility_name])
		expect(b.board == Parish.board(i) and b.crops == Parish.crops(i) and b.number == Parish.number(i), "map %d is drawn with its own fields" % i)
		expect(b.finished == scene.data["done"].has(str(i)), "map %d has a tick when its road is finished" % i)
		here += 1 if b.here else 0
		expect(b.here == (i == was), "map %d is %smarked as the open one" % [i, "" if i == was else "not "])
	expect(here == 1 and finished > 10, "one map is the open one; some are finished (%d)" % finished)
	for p in Parish.PARISHES.size():
		var head := _find(scene, "Parish_%d" % p) as Label
		var done_here := 0
		for k in Parish.EACH:
			done_here += 1 if scene.data["done"].has(str(p * Parish.EACH + k)) else 0
		var first = Parish.board(p * Parish.EACH)
		expect(head != null and head.text == "%s · %d\u00a0×\u00a0%d · %d\u00a0/\u00a0%d" % [Parish.PARISHES[p], first.w, first.h, done_here, Parish.EACH], "parish %d has its name, its size and how many roads are finished: %s" % [p, head.text if head != null else ""])
		expect(head != null and (_find(scene, "Plot_%d" % (p * Parish.EACH)) as Control).get_parent().get_child_count() == Parish.EACH, "parish %d has thirty plots" % p)
		_check_lane(_find(scene, "Strip_%d" % p))
		expect(_find(scene, "Strip_%d" % p) != null, "parish %d is a strip of land" % p)
	expect((_find(scene, "Plot_1") as Button).accessibility_name.ends_with("road finished"), "a finished map says so")
	expect((_find(scene, "Plot_%d" % was) as Button).accessibility_name.ends_with("road begun"), "the open map has a road begun")
	var before: Dictionary = scene.data["roads"].duplicate(true)
	_press(scene, "Plot_170")
	await _frames(3)
	expect(scene.index == 170 and scene.page_layer.get_child_count() == 0, "a map opens and the page goes")
	expect(scene.field_map.buttons.size() == 56 and scene.place_btn.text == "Far Acres · 21", "with its own squares and its name")
	expect(scene.data["roads"] == before and before.has(str(was)), "the map that was left keeps its road")
	expect(scene.place_btn.has_focus(), "focus is on the name of the map")
	scene.place_btn.pressed.emit()
	await _frames(4)
	expect(scene.pages.open_name == "ParishPage" and (_find(scene, "Plot_170") as Button).here, "the name of the map opens the parish map at the open map")
	expect((_find(scene, "Plot_170") as Button).has_focus(), "with focus on it")
	_press(scene, "Plot_%d" % was)
	await _frames(3)
	expect(scene.index == was and scene.road == left_as, "and back: the first map is as it was left")
	for i in [0, 179]:
		scene.pages.open_parish()
		_press(scene, "Plot_%d" % i)
		expect(scene.index == i and not scene.pages.is_open(), "map %d opens from the parish map" % i)


## The lane passes the plots in their order, none of them lies over another, and only a finished map has its piece
## of lane laid.
func _check_lane(lane) -> void:
	var rects: Array = []
	for k in Parish.EACH:
		var b = lane.get_child(k)
		expect(b.number == k + 1 and lane.finished[k] == b.finished, "%s: plot %d in its place, its piece of lane as it stands" % [lane.name, k + 1])
		expect(b.get_rect().has_point(lane.post(k)) and Rect2(Vector2.ZERO, lane.size).encloses(b.get_rect()), "%s: the lane passes plot %d, inside the land" % [lane.name, k + 1])
		for r in rects:
			expect(not r.grow(-0.5).intersects(b.get_rect().grow(-0.5)), "%s: plot %d lies over no other" % [lane.name, k + 1])
		rects.append(b.get_rect())
		if k > 0:
			var step: Vector2 = lane.post(k) - lane.post(k - 1)
			expect((absf(step.x) < 1.0) != (absf(step.y) < 1.0), "%s: plots %d and %d are neighbours on the lane" % [lane.name, k, k + 1])


func test_look_keeps_game(scene: Node) -> void:
	scene.qa_mode("mid")
	scene.on_stretch(0, 1)
	await _frames(2)
	var now := str([scene.index, scene.road, scene.done])
	scene.pages.open_menu()
	await _frames(3)
	for look in ["night", "day", "auto"]:
		_press(scene, "Look_" + look)
		await _frames(4)
		var pal: Dictionary = Palette.NIGHT if look == "night" else Palette.DAY  # a headless run has no dark mode
		expect(scene.data["look"] == look and scene.pal == pal and Save.read()["look"] == look, "Look_%s switches the look and saves it" % look)
		expect(scene.pages.open_name == "MenuPage", "Look_%s returns to the menu" % look)
		var chosen := _find(scene, "Look_" + look) as Button
		expect(chosen.accessibility_name == "%s, selected" % chosen.text, "Look_%s is marked as chosen: %s" % [look, chosen.accessibility_name])
		for other in ["night", "day", "auto"]:
			if other != look:
				expect(not (_find(scene, "Look_" + other) as Button).accessibility_name.contains("selected"), "Look_%s is not" % other)
		expect(chosen.has_focus() and chosen.get_meta("ticked", false), "focus stays on Look_%s, and it has the tick" % look)
		expect(str([scene.index, scene.road, scene.done]) == now and scene.field_map.road == scene.road and scene.field_map.pal == pal, "%s keeps the map and its road" % look)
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
	var ticked: Array = listed.filter(func(b: Button) -> bool: return b.get_meta("ticked", false))
	expect(ticked.size() == 1 and ticked[0].name == "Lang_en" and ticked[0].draw.get_connections().size() > 0, "exactly the chosen language is drawn with a tick")
	for b in listed:
		expect(b.size.y >= 52.0, "%s is at least 52 high" % b.name)
	expect((_find(scene, "Lang_en") as Button).has_focus(), "focus is on the chosen language")
	var state := str([scene.index, scene.road])
	var old_pages = scene.pages
	var old_view = scene.field_map
	_press(scene, "Lang_de")
	await _frames(4)
	expect(scene.data["lang"] == "de" and Save.read()["lang"] == "de", "choosing German saves it")
	expect(TranslationServer.get_locale() == "de", "and switches to it (%s)" % TranslationServer.get_locale())
	expect(scene.pages != old_pages and scene.field_map != old_view and is_instance_valid(scene.field_map), "the screen is built again")
	expect(scene.pages.open_name == "MenuPage" and _menu(scene) != null, "and the menu is back")
	var lang_button := _find(scene, "LanguageButton") as Button
	expect(lang_button.text == "Deutsch" and lang_button.has_focus(), "with the language named and in focus: %s" % lang_button.text)
	expect(str([scene.index, scene.road]) == state and scene.field_map.buttons.size() == scene.board.w * scene.board.h, "the map is as it was")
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
	scene.on_stretch(0, 1)
	var there: int = scene.index
	var left_as: Array = scene.road.duplicate()
	var backup := Save.backup(scene.data)
	scene.open_map(3)
	scene.pages.open_menu()
	await _frames(3)
	scene.pages.confirm_restore("this is not a backup")
	await _frames(2)
	expect(scene.pages.open_name == "MenuPage" and (_find(scene, "BackupLine") as Label).text == "No Every Field Once backup on the clipboard.", "other text is refused, and the menu says so")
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
	expect(scene.index == there and scene.road == left_as and scene.laid() > 3 and not scene.pages.is_open(), "Restore brings the backup's map back and closes the page")
	expect(Save.read()["map"] == there and Save.road(Save.read()["roads"].get(str(there)), there) == left_as, "and it is saved")
	scene.quit_app = func() -> void: quits += 1


## Android's Back, one step at a time: the restore question and the languages go back to the menu, the menu, help
## and the parish map go back to the game, and with no page open Back saves and leaves.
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
	expect(scene.page_layer.get_child_count() == 0 and scene.help_btn.has_focus(), "Back from the menu returns to the game, focus on the button that opened the sheets")
	for pair in [["help", "help_btn"], ["maps", "place_btn"]]:
		scene.qa_mode(pair[0])
		await _frames(3)
		expect(scene.pages.is_open(), "the %s page is open" % pair[0])
		expect(scene.pages.back(), "Back from the %s page is taken" % pair[0])
		await _frames(3)
		expect(scene.page_layer.get_child_count() == 0 and (scene.get(pair[1]) as Control).has_focus(), "Back from the %s page returns to the game and its button" % pair[0])
	expect(not scene.pages.back(), "Back with no page open is not taken")
	# The system's own Back: a page first, then out.
	scene.pages.open_menu()
	await _frames(3)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	expect(not scene.pages.is_open() and quits == 0, "the system's Back closes the open page and does not leave")
	scene.on_stretch(0, 1)
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(quits == 1, "with no page open it leaves (%d)" % quits)
	expect(Save.read()["map"] == scene.index and Save.read()["roads"].has(str(scene.index)), "after saving the road")
