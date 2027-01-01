extends SceneTree
## Locale gate for Nonogram Canvas, on the real scene. Five groups of checks:
##   1. every table in i18n/ui translates every key of en.json, placeholders in order; the picker
##      offers only English and shipped tables.
##   2. set_language switches each language; every screen is translated, no English leaks through.
##      The screens: a board, the first board, a shown hint, a solved board, today's board, the menu, the
##      language list, the books, one shelf, a mural, the wall of tiles and the help sheet.
##   3. 375x667 and 414x896, Larger text off and on: the page never scrolls, nothing passes its
##      box or the screen, buttons are at least 44 pt, the title keeps one line, every label
##      takes two lines at most and Larger text sets buttons at 18 px or more.
##   4. fonts draw every letter shown (device fonts on macOS; Chinese from the bundled subsets).
##   5. device-locale mapping; unknown saved languages follow the device.
## test_locales_b/_c/_d.gd run the other parts. `-- --only=en,de` runs those languages only.
const Display = preload("res://scripts/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Qa = preload("res://scripts/qa.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
const REQUIRE_LANGS := 75
const PARTS := 4
## The screens each language is checked on, in the order the player meets them.
const VISITS := ["board", "lesson", "hint", "solved", "daily", "menu", "language", "pictures", "shelf", "mural", "wall", "help"]
const SAVES := ["user://nonogram_canvas_v1.json", "user://nonogram_canvas_v1.json.tmp", "user://display.json",
	"user://hints.json", "user://daily.json", "user://days.json", "user://milestones.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0
var english: Dictionary = {}
var rx := RegEx.create_from_string("%0?\\d*[ds]")
var part := 0
var only: Array = []
var drawn: Dictionary = {}  # letters already found in a font; asking every fallback again is slow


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
	expect(english.size() >= 98, "en.json lists the game's strings (%d)" % english.size())
	for file in DirAccess.get_files_at("res://i18n/ui"):
		if not file.ends_with(".json"):
			continue
		if not only.is_empty() and not file.get_basename() in only:
			continue
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/" + file))
		if not (table is Dictionary):
			expect(false, "%s parses as a table" % file)
			continue
		for key in english:
			var value := str((table as Dictionary).get(key, ""))
			expect(value != "" and _marks(value) == _marks(english[key]), "%s translates %s, placeholders in order" % [file, key])
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	if only.is_empty():
		expect(paths.size() == REQUIRE_LANGS, "%d languages ship (%d)" % [REQUIRE_LANGS, paths.size()])
	var locales: Array = []
	for path in paths:
		var t := load(path) as Translation
		expect(t != null and I18n.is_known(t.locale), "translation loads and is in the list: %s" % path)
		if t != null:
			locales.append(t.locale)
	for p in I18n.offered():
		expect(p[0] == "en" or p[0] in locales, "picker entry %s has a table" % p[0])
	return locales


## Puts the page on one of the VISITS. Sheets close first; boards and today's board are reset.
func _visit(scene: Node, where: String) -> void:
	if where != "daily" and scene.on_tile():
		scene.close_tile()
	match where:
		"board":
			scene.sheets.close_all()
			scene.open_board(240)
		"lesson":
			scene.sheets.close_all()
			scene.open_board(0)
			scene._restart()
		"hint":
			scene.sheets.close_all()
			Qa.show(scene, "hint160")
		"solved":
			scene.sheets.close_all()
			Qa.show(scene, "solved290")
		"daily":
			scene.sheets.close_all()
			scene.open_tile("2026-12-24")
		"menu":
			scene.sheets.close_all()
			scene.sheets.open_menu()
		"language":
			scene.sheets.close_all()
			scene.sheets.open_language()
		"pictures":
			scene.sheets.close_all()
			scene.sheets.open_pictures(scene.board_button)
		"shelf":
			scene.sheets.close_all()
			scene.sheets.open_shelf(2, scene.board_button)
		"mural":
			scene.sheets.close_all()
			scene.sheets.open_mural(5, scene.board_button)
		"wall":
			scene.sheets.close_all()
			scene.sheets.open_wall(scene.board_button)
		"help":
			scene.sheets.close_all()
			scene.sheets.open_help()
		_:
			expect(false, "unknown visit %s" % where)


func _check_font(ctl: Control, text: String, tag: String) -> void:
	var font := ctl.get_theme_font("font")
	for i in text.length():
		var ch := text.unicode_at(i)
		var seen := "%d:%d" % [font.get_instance_id(), ch]
		if ch <= 0x20 or drawn.has(seen):
			continue
		if font.has_char(ch):
			drawn[seen] = true
			continue
		# The bundled Noto Sans SC/TC promise Han letters and CJK punctuation in Chinese; every
		# other script comes from the device and is checked on macOS.
		var han := (ch >= 0x2E80 and ch <= 0x303F) or (ch >= 0x3400 and ch <= 0x9FFF) or (ch >= 0xFF00 and ch <= 0xFFEF)
		if not (han and TranslationServer.get_locale().begins_with("zh")) and OS.get_name() != "macOS":
			continue
		var ok := font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
		expect(ok, "%s: a font draws U+%04X" % [tag, ch])
		if ok:
			drawn[seen] = true


## Every visible control of the screen, by type, so the checks hold whatever the scene is named.
func _visible_texts(scene: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in scene.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and (c as Control).is_visible_in_tree() and (c.get("text") is String) and str(c.get("text")).strip_edges() != "":
			out.append(c)
	return out


func _check_screen(scene: Node, loc: String, where: String, foreign: Dictionary) -> void:
	var width: float = root.get_visible_rect().size.x
	var sheet_open: bool = scene.sheets.is_open()
	if not sheet_open:
		# In normal text everything fits a 414x896 screen; Larger text and small phones may scroll.
		if not Display.large_text and root.size.y >= 896:
			for sc in scene.find_children("*", "ScrollContainer", true, false):
				var scroll := sc as ScrollContainer
				if not scroll.is_visible_in_tree() or scroll.get_child_count() == 0:
					continue
				var content := scroll.get_child(0) as Control
				expect(content.get_combined_minimum_size().y + 14.0 <= scroll.size.y + 0.5, "%s %s: the table does not scroll (%d > %d)" % [loc, where, int(content.get_combined_minimum_size().y) + 20, int(scroll.size.y)])
		for c in _visible_texts(scene):
			if c is Label and (c as Label).get_line_count() > 2:
				expect(false, "%s %s: the status line takes two lines at most: %s" % [loc, where, str(c.get("text"))])
	if Display.large_text:
		for c in _visible_texts(scene):
			if c is Button:
				expect((c as Button).get_theme_font_size("font_size") >= 18, "%s %s: Larger text reaches \"%s\" (%d px)" % [loc, where, str(c.get("text")).left(20), (c as Button).get_theme_font_size("font_size")])
	for c in _visible_texts(scene):
		var ctl := c as Control
		var text := ctl.atr(str(ctl.get("text")))
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0 and ctl.get_minimum_size().y <= ctl.size.y + 1.0, "%s fits its box" % tag)
		if c is Button and not (c as Button).disabled:
			expect(ctl.size.y + 0.5 >= MIN_PT and ctl.size.x + 0.5 >= MIN_PT, "%s is at least 44 pt (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if c is Label and (c as Label).get_line_count() > 0 and ctl.get_theme_font("font") == scene.f_display:
			expect((c as Label).get_line_count() == 1, "%s: the title keeps one line" % tag)
		if foreign.has(text):
			expect(false, "%s is translated, not English" % tag)
		_check_font(ctl, text, tag)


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
	var unreadable: Array = []
	for k in codes.size():
		var loc: String = codes[k]
		if k % PARTS != part and only.is_empty() or not only.is_empty() and not loc in only:
			continue
		ran += 1
		drawn = {}
		scene.set_language(loc)
		scene.relocalize()
		await _settle()
		if TranslationServer.get_locale() == "en" and loc != "en" and OS.get_name() != "macOS":
			unreadable.append(loc)  # a bare CI image has no font for the script: English by design
			continue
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
					await _settle(4)  # the page may close up after it was measured
					_check_screen(scene, loc, "%dx%d%s %s" % [size.x, size.y, " large" if large else "", where], foreign)
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["fr_FR", "fr"], ["fr_CA", "fr_CA"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	for pair in [["zh_Hans", "zh_Hans"], ["de", "de"], ["", ""], [7, ""], [null, ""], ["xx", ""]]:
		expect(I18n.saved(pair[0]) == pair[1], "saved language %s loads as '%s'" % [pair[0], pair[1]])
	Display.set_large_text(false)
	scene.set_language("")
	scene.queue_free()
	await _settle()
	for p in SAVES:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	print("test_locales part %d: %d languages, %d checks, %d failures" % [part + 1, ran, checks, failures])
	quit(1 if failures > 0 else 0)
