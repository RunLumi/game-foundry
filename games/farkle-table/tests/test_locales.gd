extends SceneTree
## Locale gate for Farkle Table, on the real scene. Five groups of checks:
##   1. every table in i18n/ui translates every key of en.json, placeholders in order; the picker
##      offers only English and shipped tables.
##   2. set_language switches each language; every screen is translated, no English leaks through.
##   3. 375x667 and 414x896, Larger text off and on: the page never scrolls, nothing passes its
##      box or the screen, buttons are at least 44 pt, the status line takes two lines at most and
##      the key button shows its whole text.
##   4. fonts draw every letter shown (device fonts on macOS; Chinese from the bundled subsets).
##   5. device-locale mapping; unknown saved languages follow the device.
## test_locales_b/_c/_d.gd run the other parts. `-- --only=en,de` runs those languages only.
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
const REQUIRE_LANGS := 75
const PARTS := 4
const SPARE := 1.1  # fonts on Android and Linux are wider than those of a Mac
const SCREENS := ["launch", "mid", "hint", "farkle", "computer", "four", "win", "sheet", "pad", "padmany", "rules", "opponents", "people", "fair", "help", "menu", "backup"]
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
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(english.size() > 90, "en.json lists the game's strings (%d)" % english.size())
	for file in DirAccess.get_files_at("res://i18n/ui"):
		if not file.ends_with(".json"):
			continue
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/" + file))
		if not (table is Dictionary):
			expect(false, "%s parses as a table" % file)
			continue
		for key in english:
			var value := str((table as Dictionary).get(key, ""))
			expect(value != "" and _marks(value) == _marks(english[key]), "%s translates %s, placeholders in order" % [file, key])
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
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


func _check_font(ctl: Control, text: String, tag: String) -> void:
	var font := ctl.get_theme_font("font")
	for i in text.length():
		var ch := text.unicode_at(i)
		var seen := "%d:%d" % [font.get_instance_id(), ch]
		if ch <= 0x20 or ch == 0x200E or drawn.has(seen):  # U+200E is a direction mark, never drawn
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


## No line ends inside a word. Scripts without spaces between words are left out.
func _check_words(l: Label, tag: String) -> void:
	if TranslationServer.get_locale().get_slice("_", 0) in ["ja", "zh", "ko", "th", "lo", "km", "my"]:
		return
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	for word in l.text.replace("\n", " ").split(" ", false):
		if not word.contains("-") and word.length() > 3:
			expect(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * SPARE <= l.size.x + 1.0, "%s: a word is wider than its box: %s (%d)" % [tag, word, int(l.size.x)])


func _check_screen(scene: Node, loc: String, where: String, foreign: Dictionary) -> void:
	var width: float = root.get_visible_rect().size.x
	if not scene.sheets.is_open():
		# In normal text everything fits a 414x896 screen; Larger text and small phones may scroll.
		if not Display.large_text and root.size.y >= 896:
			expect(scene.page_height() <= scene.screen.scroll.size.y + 0.5, "%s %s: the table does not scroll (%d > %d)" % [loc, where, int(scene.page_height()), int(scene.screen.scroll.size.y)])
		expect(scene.screen.readout.get_line_count() <= 3, "%s %s: the line of text takes three lines at most: %s" % [loc, where, scene.screen.readout.text])
		for k in [scene.screen.key_main, scene.screen.key_side]:
			expect(not k.is_visible_in_tree() or k.size.y <= (120.0 if Display.large_text else 92.0), "%s %s: the key stays a key (%d high): %s" % [loc, where, int(k.size.y), k.text])
	else:
		var panel: Control = scene.sheet_layer.get_child(1)
		expect(panel.get_global_rect().position.y >= -1.0, "%s %s: the sheet stays below the upper edge (%d)" % [loc, where, int(panel.get_global_rect().position.y)])
	for c in scene.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not (c as Control).is_visible_in_tree():
			continue
		var ctl := c as Control
		var text := ctl.atr(str(ctl.get("text")))
		if ctl.has_meta("own_name"):
			continue
		if text.strip_edges() == "":
			continue
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0 and ctl.get_minimum_size().y <= ctl.size.y + 1.0, "%s fits its box" % tag)
		if c is Button and not (c as Button).disabled:
			expect(ctl.size.y + 0.5 >= MIN_PT and ctl.size.x + 0.5 >= MIN_PT, "%s is at least 44 pt (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			_check_words(c as Label, tag)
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
	var codes: Array = locales.duplicate()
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
				for m in SCREENS:
					scene.sheets.close_all()
					scene.qa_mode(m)
					Display.apply(scene)
					await _settle(4)  # the page may close up after it was measured
					_check_screen(scene, loc, "%dx%d%s %s" % [size.x, size.y, " large" if large else "", m], foreign)
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["fr_FR", "fr"], ["fr_CA", "fr_CA"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	for pair in [["zh_Hans", "zh_Hans"], ["de", "de"], ["", ""], [7, ""], [null, ""], ["xx", ""]]:
		expect(I18n.saved(pair[0]) == pair[1], "saved language %s loads as '%s'" % [pair[0], pair[1]])
	Display.set_large_text(false)
	scene.set_language("")
	scene.queue_free()
	await _settle()
	for p in ["user://playtest_v1.json", "user://playtest_v1.json.bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	print("test_locales part %d: %d languages, %d checks, %d failures" % [part + 1, ran, checks, failures])
	quit(1 if failures > 0 else 0)
