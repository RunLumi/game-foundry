extends SceneTree
## Locale gate for Sliding Tiles, on the real scene. Groups of checks:
##   1. every table in i18n/ui translates every key of en.json, placeholders in order; the picker
##      offers only English and shipped tables; more than 30 languages ship.
##   2. set_language switches each shipped language; every sheet and page is translated.
##   3. 375x667 and 414x896, Larger text off and on: the page never scrolls, nothing passes its box
##      or the screen, buttons are at least 44 pt, the title keeps one line.
##   4. fonts draw every letter shown.
##   5. device-locale mapping; unknown saved languages follow the device.
## test_locales_b/_c/_d.gd run the languages of the other parts (index modulo 4).
const Display = preload("res://scripts/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Qa = preload("res://scripts/qa.gd")
const Rules = preload("res://scripts/rules.gd")
const LocaleGate = preload("res://tests/locale_gate.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const REQUIRE_LANGS := 31
const PARTS := 4
## The screens each language is checked on, in the order the player meets them.
const VISITS := ["board", "refused", "hint", "solved", "daily", "menu", "language", "books", "book", "plan", "confirm", "help"]
const SAVES := ["user://sliding_tiles_v2.json", "user://sliding_tiles_v2.json.tmp", "user://display.json",
	"user://hints.json", "user://daily.json", "user://milestones.json", "user://best_moves.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0
var english: Dictionary = {}
var rx := RegEx.create_from_string("%0?\\d*[ds]")
var part := 0
var only: Array = []
var drawn: Dictionary = {}  # letters already found in a font


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(400.0).timeout.connect(func() -> void:
		push_error("FAIL: locales watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 2) -> void:
	for i in frames:
		await process_frame


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _table_checks() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(english.size() > 100, "en.json lists the game's strings (%d)" % english.size())
	for file in DirAccess.get_files_at("res://i18n/ui"):
		if not file.ends_with(".json") or (not only.is_empty() and not file.get_basename() in only):
			continue
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/" + file))
		if not (table is Dictionary):
			expect(false, "%s parses as a table" % file)
			continue
		for key in english:
			var value := str((table as Dictionary).get(key, ""))
			expect(value != "" and _marks(value) == _marks(english[key]), "%s translates %s, placeholders in order" % [file, key])
	return _shipped()


## The locales shipped in project.godot; the picker offers them and English.
func _shipped() -> Array:
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	if only.is_empty():
		expect(paths.size() >= REQUIRE_LANGS, "more than %d languages ship (%d)" % [REQUIRE_LANGS, paths.size()])
	var locales: Array = []
	for path in paths:
		var t := load(path) as Translation
		expect(t != null and I18n.is_known(t.locale), "translation loads and is in the list: %s" % path)
		if t != null:
			locales.append(t.locale)
	for p in I18n.offered():
		expect(p[0] == "en" or p[0] in locales, "picker entry %s has a table" % p[0])
	return locales


## Puts the page on one of the VISITS. Sheets close first.
func _visit(scene: Node, where: String) -> void:
	if where != "daily" and scene.in_daily():
		scene.close_daily()
	scene.sheets.close_all()
	match where:
		"board":
			scene.open_board(0)
		"refused":
			scene.open_board(0)
			scene._refuse(_out_of_line(scene))
		"hint":
			Qa.show(scene, "hint1")
		"solved":
			Qa.show(scene, "solved1")
		"daily":
			scene.open_daily()
		"menu":
			scene.sheets.open_menu()
		"language":
			scene.sheets.open_language()
		"book":
			scene.sheets.open_book(2, scene.boards_button)
		"books":
			scene.sheets.open_books(scene.boards_button)
		"plan":
			scene.sheets.open_plan(scene.plan)
		"confirm":
			scene.sheets.confirm_restart()
		"help":
			scene.sheets.open_help(scene.help_button)
		_:
			expect(false, "unknown visit %s" % where)


func _out_of_line(scene: Node) -> int:
	for cell in scene.tray["n"] * scene.tray["n"]:
		if Rules.line(scene.tray["n"], scene.part["entries"], cell).is_empty() and cell != scene.part["entries"].find(0):
			return cell
	return 0


func _run() -> void:
	Display.clear_saved()
	var locales := _table_checks()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(5)
	expect(scene.f_display is Font and scene.f_ui is Font and scene.f_ui_bold is Font, "the title, UI and bold UI fonts exist")
	var codes: Array = locales.duplicate()
	if not codes.has("en"):
		codes.append("en")
	codes.sort()
	var ran := 0
	for k in codes.size():
		var loc: String = codes[k]
		if k % PARTS != part and only.is_empty() or not only.is_empty() and not loc in only:
			continue
		ran += 1
		await _language(scene, loc)
	_device_and_saved()
	Display.set_large_text(false)
	scene.set_language("")
	scene.queue_free()
	await _settle()
	for p in SAVES:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("test_locales.gd checks=%d failures=%d (part %d, %d languages)" % [checks, failures, part + 1, ran])
	quit(1 if failures > 0 else 0)


func _language(scene: Node, loc: String) -> void:
	drawn = {}
	scene.set_language(loc)
	scene.relocalize()
	await _settle()
	if TranslationServer.get_locale() == "en" and loc != "en" and OS.get_name() != "macOS":
		print("  %s: no font on this machine, English by design" % loc)  # a bare CI image; macOS has them all
		return
	expect(TranslationServer.get_locale() == loc, "%s: the picker switches to it" % loc)
	var foreign: Dictionary = {}  # English strings that read differently in this language
	for key in english:
		if loc != "en" and I18n.t(key) != english[key]:
			foreign[english[key]] = true
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			for where in VISITS:
				_visit(scene, where)
				Display.apply(scene)
				await _settle(4)
				LocaleGate.check_screen(self, scene, loc, "%dx%d%s %s" % [size.x, size.y, " large" if large else "", where], foreign, drawn)


func _device_and_saved() -> void:
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["fr_FR", "fr"], ["fr_CA", "fr_CA"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	for pair in [["zh_Hans", "zh_Hans"], ["de", "de"], ["", ""], [7, ""], [null, ""], ["xx", ""]]:
		expect(I18n.saved(pair[0]) == pair[1], "saved language %s loads as '%s'" % [pair[0], pair[1]])
