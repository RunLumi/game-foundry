extends SceneTree
## Locale gate for Cribbage Table, on the real scene. English always runs; each shipped
## language runs too (a full run needs REQUIRE_MIN_LANGS shipped). Five groups of checks:
##   1. every table in i18n/ui translates every key of en.json, placeholders in order; the picker
##      offers only English and shipped tables.
##   2. set_language switches each language; menu, play, hint, help, last hand, finished match and
##      language list are translated, with no English leaking through.
##   3. 375x667 and 414x896, Larger text off and on: no page scroll, nothing past its box or the
##      screen, seat names clear of scores, buttons >= 44 pt, status two lines at most. Clipped
##      labels must fit; the key button and seat names fit in full, others are printed as one
##      "clipped:" line per language and label.
##   4. fonts draw every letter shown (device fonts on macOS; Chinese from the bundled subsets).
##   5. device-locale mapping; a save without "lang" still loads.
## test_locales_b/_c/_d.gd run the other parts. `-- --only=en,de` runs those languages only
## (a partial run: the minimum-languages floor is not enforced).
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Saves = preload("res://scripts/saves.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
## Enforced on the full run: English plus 30 languages.
const REQUIRE_MIN_LANGS := 31
const PARTS := 4
const PLACEHOLDER := "%0?\\d*[ds]"
const SCREENS := ["deal", "throw", "mid", "show", "counted", "last", "win", "finished", "help"]
const KEY_PAD := 28.0  # the room the key button's text gets, as hud.gd measures it
var checks: int = 0
var failures: int = 0
var english: Dictionary = {}
var rx := RegEx.create_from_string(PLACEHOLDER)
var part := 0
var ran := 0
var only: Array = []
var partial := false
var clipped: Dictionary = {}
var drawn: Dictionary = {}  # letters already found in a font; asking every fallback font again is slow


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(900.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


## Checks every table in i18n/ui (so an unfinished one shows at once) and returns the
## languages that are shipped in project.godot.
func _table_checks() -> Array:
	english = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	expect(english.size() > 100, "en.json lists the game's strings (%d)" % english.size())
	for file in DirAccess.get_files_at("res://i18n/ui"):
		if not file.ends_with(".json"):
			continue
		var code := file.get_basename()
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/" + file))
		if not (table is Dictionary):
			expect(false, "%s parses as a table" % file)
			continue
		for key in english:
			var value := str((table as Dictionary).get(key, ""))
			expect(value != "", "%s translates %s" % [code, key])
			if value != "":
				expect(_marks(value) == _marks(english[key]), "%s keeps placeholders in order in %s" % [code, key])
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	partial = not only.is_empty()
	if not partial:
		expect(paths.size() >= REQUIRE_MIN_LANGS, "at least %d languages ship (%d)" % [REQUIRE_MIN_LANGS, paths.size()])
	print("test_locales: languages shipped=%d%s" % [paths.size(), " (partial run: %s)" % ",".join(only) if partial else ""])
	var locales: Array = []
	for path in paths:
		var t := load(path) as Translation
		expect(t != null, "translation loads: %s" % path)
		if t == null:
			continue
		locales.append(t.locale)
		expect(I18n.is_known(t.locale), "%s is a language in the list" % t.locale)
	for p in I18n.offered():
		expect(p[0] == "en" or p[0] in locales, "picker entry %s has a table" % p[0])
	return locales


func _texts(node: Node) -> Array:
	var out: Array = []
	for c in node.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and (c as Control).is_visible_in_tree() and str(c.get("text")).strip_edges() != "":
			out.append(c)
	return out


func _width(ctl: Control, text: String) -> float:
	return ctl.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, ctl.get_theme_font_size("font_size")).x


func _height(ctl: Control, text: String, width: float) -> float:
	return ctl.get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, ctl.get_theme_font_size("font_size")).y


func _two_lines(status: Label, text: String) -> bool:
	# Tall scripts (Kannada) make a line higher than the font's own height; three lines would be 3.0.
	if text == status.text and (status.get_line_count() > 2 or status.get_visible_line_count() < status.get_line_count()):
		return false
	return _height(status, text, status.size.x) <= 2.3 * status.get_theme_font("font").get_height(status.get_theme_font_size("font_size"))


func _check_screen(scene: Node, loc: String, where: String, translated: Dictionary) -> void:
	var width: float = scene.get_viewport().get_visible_rect().size.x
	if scene.sheets.page == "":
		expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s %s: the page does not scroll (%d > %d)" % [loc, where, int(scene.page.get_combined_minimum_size().y), int(scene.scroll.size.y)])
	var translatable: Dictionary = {}  # English strings that have a translation
	for key in english:
		if translated.get(key, english[key]) != english[key]:
			translatable[english[key]] = key
	var must: Array = [scene.hud.key_btn]
	for p in scene.hud.plaques:
		must.append(p["name"])
	for c in _texts(scene):
		var ctl := c as Control
		var text := ctl.atr(str(ctl.get("text"))).replace(" ✓", "")
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		if c == scene.hud.key_btn:
			expect(_height(ctl, text, ctl.size.x - KEY_PAD) <= ctl.size.y + 0.5, "%s: the key button shows all of its text" % tag)
		elif c in must:
			expect(_width(ctl, text) <= ctl.size.x + 1.0, "%s: the seat name fits in full (%d > %d)" % [tag, int(_width(ctl, text)), int(ctl.size.x)])
		elif bool(ctl.get("clip_text")):
			if _width(ctl, text) > ctl.size.x + 1.0:
				clipped[text.left(40)] = true
		else:
			expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0, "%s fits its box (%d > %d)" % [tag, int(ctl.get_minimum_size().x), int(ctl.size.x)])
		if c is BaseButton and not (c as BaseButton).disabled and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			expect(ctl.size.y + 0.5 >= MIN_PT and ctl.size.x + 0.5 >= MIN_PT, "%s is at least 44 pt (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if not loc.begins_with("en"):
			expect(not translatable.has(text), "%s is translated, not English" % tag)
		_check_font(ctl, text, tag)
	if scene.disc.is_visible_in_tree() and scene.disc_top.text != "":
		# The label's line and the number's digits do not touch.
		var top: Label = scene.disc_top
		var num: Label = scene.disc_num
		var top_end := top.position.y + minf(top.size.y, top.get_theme_font("font").get_ascent(top.get_theme_font_size("font_size")) + 4.0)
		var digits := num.get_theme_font_size("font_size") * 0.7  # Lora's figures
		var num_start := num.position.y + (num.size.y - digits) * 0.5
		expect(top_end <= num_start + 4.0, "%s %s: the disc's label is clear of its number (%d, %d)" % [loc, where, int(top_end), int(num_start)])
	expect(_two_lines(scene.hud.status, scene.hud.status.text), "%s %s: the status line fits two lines" % [loc, where])
	for c in scene.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not (c is BaseButton or c is PanelContainer or c is ScrollContainer) or not ctl.is_visible_in_tree() or ctl.size.x <= 0.0:
			continue
		var r := ctl.get_global_rect()
		expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s %s: %s stays on screen (x %d..%d of %d)" % [loc, where, ctl.name, int(r.position.x), int(r.end.x), int(width)])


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
		# The bundled Noto Sans SC/TC promise Han letters and CJK punctuation in Chinese;
		# Hangul, kana and every other script come from the device, checked on macOS.
		var han := (ch >= 0x2E80 and ch <= 0x303F) or (ch >= 0x3400 and ch <= 0x9FFF) or (ch >= 0xF900 and ch <= 0xFAFF) or (ch >= 0xFF00 and ch <= 0xFFEF)
		var bundled := han and TranslationServer.get_locale().begins_with("zh")
		if not bundled and OS.get_name() != "macOS":
			continue  # device fonts differ by platform; checked on macOS and in captures
		var ok := font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
		expect(ok, "%s: a font draws U+%04X" % [tag, ch])
		if ok:
			drawn[seen] = true


func _plaque_spacing(scene: Node, loc: String) -> void:
	for p in scene.hud.plaques:
		var name_r: Rect2 = (p["name"] as Control).get_global_rect()
		var num_r: Rect2 = (p["num"] as Control).get_global_rect()
		expect(name_r.end.x <= num_r.position.x + 1.0, "%s: a seat name ends before its score" % loc)


## The two longest status lines of the game: the hint for two cards, and the scoring line
## with a "You: ... · Computer: ..." pair. Each must fit two lines at 375x667.
func _longest_status(scene: Node, loc: String, where: String, translated: Dictionary) -> void:
	var status: Label = scene.hud.status
	var name := Rules.name_card(24)  # queen of diamonds
	scene.sheets.close_sheets()
	scene.qa_mode("throw")
	scene.hint()
	Display.apply(scene)
	await _settle()
	var hint_text: String = status.text
	expect(hint_text.begins_with(I18n.t("Hint: %s.").split("%s")[0]), "%s %s: the status shows the hint (%s)" % [loc, where, hint_text])
	expect(_two_lines(status, hint_text), "%s %s: the longest hint fits two lines" % [loc, where])
	scene.hinted = false
	scene.news = ["%s: %s +2" % [scene.who(0), name], "%s: %s +2" % [scene.who(1), name]]
	scene.render()
	await _settle()
	var pair_text: String = status.text
	expect(_two_lines(status, pair_text), "%s %s: the scoring line fits two lines (%s)" % [loc, where, pair_text])
	scene.news = []
	scene.hinted = false


func _add_statistics_switch(scene: Node) -> void:
	var anchor: Node = scene.sheet_layer.find_child("DisplayHighContrastToggle", true, false)
	expect(anchor != null, "the menu has the switch that the statistics switch follows")
	if anchor == null:
		return
	var b := anchor.duplicate(0) as Button
	b.name = "TelemetryShareToggle"
	b.text = "Share anonymous usage statistics"
	b.accessibility_name = b.text
	anchor.get_parent().add_child(b)


func _open(scene: Node, screen: String) -> void:
	scene.qa_mode("win" if screen == "finished" else screen)
	if screen == "finished":
		scene.sheets.close_sheets()


func _run() -> void:
	Display.clear_saved()
	var locales := _table_checks()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(6)
	var codes: Array = ["en"]
	for loc in locales:
		if loc != "en":
			codes.append(loc)
	codes.sort()
	var unreadable: Array = []
	for k in codes.size():
		if k % PARTS != part:
			continue
		var loc: String = codes[k]
		if not only.is_empty() and not loc in only:
			continue
		var t := TranslationServer.get_translation_object(loc)
		var translated: Dictionary = {}
		for key in english:
			translated[key] = String(t.get_message(key)) if t != null and t.locale == loc else english[key]
		clipped = {}
		drawn = {}
		ran += 1
		scene.set_language(loc)
		await _settle()
		if TranslationServer.get_locale() != loc and OS.get_name() != "macOS" and TranslationServer.get_locale() == "en":
			# A bare CI image has no font for the script: the game shows English by design.
			unreadable.append(loc)
			continue
		expect(TranslationServer.get_locale() == loc, "%s: the picker switches to it (got %s)" % [loc, TranslationServer.get_locale()])
		expect(scene.sheets.help_return == scene.hud.menu_btn, "%s: the menu is open again after switching" % loc)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				var where := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
				scene.sheets.open_menu()
				_add_statistics_switch(scene)
				Display.apply(scene)
				await _settle()
				_check_screen(scene, loc, where + " menu", translated)
				for m in SCREENS:
					scene.sheets.close_sheets()
					_open(scene, m)
					Display.apply(scene)
					await _settle()
					_check_screen(scene, loc, "%s %s" % [where, m], translated)
					if m == "mid":
						_plaque_spacing(scene, "%s %s" % [loc, where])
				if size == SIZES[0]:
					await _longest_status(scene, loc, where, translated)
		for text in clipped:
			print("clipped: %s %s" % [loc, text])
	# A device locale that ships nothing falls back to English; regional ones find their table.
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["es_MX", "es_MX"], ["fr_FR", "fr"], ["fr_CA", "fr_CA"],
			["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"], ["zh_TW", "zh_Hant"], ["nn_NO", "nb"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "device locale %s maps to %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	# Right to left scripts mirror the menus; the card table keeps its seats.
	expect(I18n.direction() == Control.LAYOUT_DIRECTION_LTR or TranslationServer.get_locale().split("_")[0] in I18n.RTL,
		"the layout direction follows the language")
	# An old save has no "lang" key and must load as the device language; a saved language is kept.
	Saves.write("user://playtest_v1.json", {"scores": [0, 0], "dealer": 0})
	scene._load()
	expect(scene.lang == "", "a save without a language key loads as the device language")
	Saves.write("user://playtest_v1.json", {"scores": [0, 0], "dealer": 0, "lang": "en"})
	scene._load()
	expect(scene.lang == "en", "a saved language is kept")
	Display.set_large_text(false)
	scene.set_language("")
	scene.persist()
	if not unreadable.is_empty():
		print("test_locales: no font on this machine, showed English (by design): %s" % ", ".join(unreadable))
	print("test_locales: %d checks, %d failures, %d languages run in this part" % [checks, failures, ran])
	quit(1 if failures > 0 else 0)
