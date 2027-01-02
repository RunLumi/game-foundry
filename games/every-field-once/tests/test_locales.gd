extends SceneTree
## Every shipped language on the real scene (languages with a file in i18n/ui/): complete tables with the same
## placeholders in the same order, no English left over except the words in SAME_OK, a font for every letter and
## one font for each word; nothing past its box or the screen, targets of 44 pt, no scrolling to play, the
## sentence whole, the name of the map and the main button holding their words, at 375x667 and 414x896, Larger text off and on.
## Vietnamese is not shipped. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const GuidePage = preload("res://scripts/guide_page.gd")
const Pages = preload("res://scripts/pages.gd")
const Clerk = preload("res://scripts/clerk.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Parish = preload("res://scripts/parish.gd")

const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
## Pages that cover the play screen and may scroll.
const PAGES := ["maps", "menu", "help", "languages"]
const SCREENS := ["first", "map1", "mid", "big", "last", "hint", "astray", "trouble", "done", "done1", "map179done", "maps", "menu", "help", "languages"]
## Words that are the same as English in some languages, and the name of the game.
const SAME_OK := ["Every Field Once", "Menu", "Support", "Backup", "Copy", "Automatic", "Restore", "Vibration", "Help", "Hint", "%s, selected", "Version %s"]
## Scripts written without spaces may break anywhere.
const NO_SPACES := ["ja", "th", "zh_Hans", "zh_Hant"]
## The languages are split between four test files that run at the same time.
const PARTS := 4
var part := 0
var checks := 0
var failures := 0
var english: Dictionary = {}
var rx := RegEx.create_from_string("%[ds]")
var reported := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _file(code: String) -> String:
	return "res://i18n/ui/%s.json" % code


## The languages that have a table in i18n/ui/, in LANGS order.
func _have() -> Array:
	var out: Array = []
	for p in I18n.LANGS:
		if FileAccess.file_exists(_file(p[0])):
			out.append(p[0])
	return out


func _table(code: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_file(code)))


func _tables() -> void:
	english = _table("en")
	expect(I18n.LANGS.size() == 36, "36 languages (%d)" % I18n.LANGS.size())
	expect(english.size() > 0, "en.json has strings")
	for code in _have():
		var t := _table(code)
		expect(not t.is_empty(), "%s: the table reads" % code)
		for key in english:
			var v := String(t.get(key, ""))
			expect(v != "", "%s translates: %s" % [code, key])
			expect(_marks(v) == _marks(key), "%s keeps placeholders in order: %s" % [code, key])
			if code != "en":
				expect(v != key or key in SAME_OK, "%s is not English: %s" % [code, key])
		for key in t:
			expect(english.has(key), "%s has no key that English lacks: %s" % [code, key])
	_every_string_is_listed()


## A new string in code must reach the table, or it would show in English everywhere.
func _every_string_is_listed() -> void:
	# Also the names of drawn buttons (Screen.icon) and of pages (pages.page), which are translated where they are used.
	var lit := RegEx.create_from_string("(?:(?:\\btr|I18n\\.t)\\(|heading\\(v, |switch_row\\(v, \"[A-Za-z]+\", |icon\\(host, \"[a-z]+\", |page\\(\"[A-Za-z]+\", )\"([^\"]+)\"")
	var found := 0
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in lit.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				found += 1
				expect(english.has(m.get_string(1)), "%s: \"%s\" is in en.json" % [file, m.get_string(1)])
	expect(found >= 40, "the strings in the scripts were found (%d)" % found)
	_every_table_string_is_listed()


## Strings kept in tables and passed through I18n.t() by name.
func _every_table_string_is_listed() -> void:
	var named: Array = Pages.LOOK_TEXT.values()
	for row in GuidePage.STEPS + GuidePage.KEY:
		named.append(row[1])
	named.append_array(GuidePage.WHY)
	named.append_array(GuidePage.NOTES)
	named.append_array([GuidePage.WHY_NONE, GuidePage.WHERE])
	named.append_array([Clerk.COACH_DRAG, Clerk.COACH_RING, Clerk.COACH_STONE, Clerk.PROGRESS, Clerk.HOME, Clerk.HOME_HELPED, Clerk.WRONG, Clerk.RUNS, Clerk.CHOSEN])
	named.append_array(Clerk.REASONS.values())
	named.append_array(Clerk.TROUBLE.values())
	named.append_array(Parish.PARISHES)
	named.append_array(Nudges.OPEN_ROAD)
	named.append_array(Nudges.LAST_MAP)
	for line in Nudges.OPEN_ROAD + Nudges.LAST_MAP:
		for code in _have():
			expect(String(_table(code).get(line, "")).count("{context}") == 1, "%s keeps the name in the nudge: %s" % [code, line])
	# The shared kits name their switches themselves.
	named.append_array(["Sound", "Vibration", "Larger text", "High contrast"])
	for s in named:
		expect(english.has(s), "\"%s\" is in en.json" % s)
	# And nothing is in the table that no script says: a translator's work would be wasted on it.
	var all_source := ""
	for dir in ["res://scripts", "res://scripts/kit", "res://scripts/telemetry", "res://scripts/foundry"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				all_source += FileAccess.get_file_as_string(dir + "/" + file)
	for key in english:
		expect(all_source.contains("\"%s\"" % key), "a script says \"%s\"" % key)


## Vietnamese is not shipped in our games: no table, no language, no entry in the picker.
func _no_vietnamese(scene: Node) -> void:
	for file in DirAccess.get_files_at("res://i18n/ui") + DirAccess.get_files_at("res://i18n"):
		expect(not file.begins_with("vi.") and not file.begins_with("vi_") and not file.contains(".vi."), "no Vietnamese file (%s)" % file)
	for p in I18n.LANGS:
		expect(p[0].get_slice("_", 0) != "vi" and p[1] != "Tiếng Việt", "no Vietnamese language (%s)" % p[0])
	var header := FileAccess.get_file_as_string("res://i18n/strings.csv").get_slice("\n", 0).strip_edges()
	expect(not "vi" in header.split(","), "no Vietnamese column in strings.csv")
	expect(I18n.best_match("vi_VN") == "en", "a device set to Vietnamese shows English (%s)" % I18n.best_match("vi_VN"))
	scene.pages.open_languages()
	var menu: Node = scene.page_layer
	expect(menu.find_child("Lang_en", true, false) != null, "the picker lists the languages")
	expect(menu.find_children("Lang_vi*", "", true, false).is_empty(), "the picker has no Vietnamese")
	scene.pages.close()


## No word may take its letters from two fonts: a font with a few stray letters of a script must not mix
## them into words drawn by another.
func _one_font_a_word(scene: Node, code: String) -> void:
	var table := _table(code)
	for f in [scene.f_ui, scene.f_ui_bold, scene.f_title]:
		var base: Font = f.duplicate()
		base.fallbacks = []
		for key in english:
			for word in String(table.get(key, "")).split(" ", false):
				var own := 0
				var other := 0
				for i in word.length():
					var ch: String = word[i]
					if ch.to_upper() == ch.to_lower():
						continue  # digits, marks and letters without case
					if base.has_char(ch.unicode_at(0)):
						own += 1
					else:
						other += 1
				expect(own == 0 or other == 0, "%s: one font draws the word %s" % [code, word])


## Every letter of every translated string is drawn, by the text font or one of its fallbacks.
func _letters_drawn(scene: Node, code: String) -> void:
	var table := _table(code)
	for key in english:
		var v := String(table.get(key, ""))
		expect(I18n.renders(scene.f_ui, v), "%s: every letter of \"%s\" is drawn" % [code, v.left(36)])


func _check(scene: Node, code: String, where: String) -> void:
	var width: float = scene.get_viewport_rect().size.x
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0:
			continue
		var tag := "%s %s: %s" % [code, where, c.name]
		if c is Label or c is Button:
			tag = "%s %s: \"%s\"" % [code, where, c.atr(c.text).left(36)]
		if c is Label or c is BaseButton or c is PanelContainer:
			var r := c.get_global_rect()
			expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (%d..%d of %d)" % [tag, r.position.x, r.end.x, width])
			expect(c.get_minimum_size().x <= c.size.x + 1.0, "%s fits its box" % tag)
		if c is BaseButton and not c.disabled:
			expect(c.size.y >= 43.5 and c.size.x >= 43.5, "%s is at least 44 pt (%dx%d)" % [tag, c.size.x, c.size.y])
		if (c is Label or c is Button) and c.text != "":
			_check_text(c, code, tag)


func _check_text(c: Control, code: String, tag: String) -> void:
	var text: String = c.atr(c.get("text"))
	var font := c.get_theme_font("font")
	if code != "en":
		expect(not english.has(text) or text in SAME_OK or String(TranslationServer.translate(text)) == text, "%s is translated" % tag)
	if c is Button and not c is CheckButton:
		var px := c.get_theme_font_size("font_size")
		var box := c.get_theme_stylebox("normal")
		var room := c.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) - (28.0 if (c as Button).icon != null and (c as Button).icon_alignment == HORIZONTAL_ALIGNMENT_LEFT else 0.0)
		for word in text.split(" ", false):
			# Scripts written without spaces may break anywhere.
			if not code in NO_SPACES + ["ko"]:
				var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				expect(w <= room + 1.0, "%s: the word %s fits (%d of %d)" % [tag, word, w, room])
	# Chinese comes from the bundled fonts, so it must be drawn on every system. The other languages' own
	# names in the language list come from the device; a CI machine has no Korean or Hindi font.
	var others_name := I18n.LANGS.any(func(p: Array) -> bool: return p[1] == text and p[0] != code)
	if OS.get_name() == "macOS" or (code.begins_with("zh") and not others_name):
		for i in text.length():
			var ch := text.unicode_at(i)
			if ch > 0x20 and not (ch >= 0x2066 and ch <= 0x2069) and not font.has_char(ch) and not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch)):
				expect(false, "%s: no font draws U+%04X" % [tag, ch])
				return


func _open(scene: Node, screen: String) -> void:
	match screen:
		"languages":
			scene.pages.open_languages()
		_:
			scene.qa_mode(screen)


## A wrapped, clipped label of the play screen holds its whole text.
func _check_whole(l: Label, code: String, tag: String) -> void:
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var tall := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, px).y
	expect(tall <= l.size.y + 0.5, "%s is whole (%d of %d high): %s" % [tag, tall, l.size.y, l.text])
	# The label itself knows best: a clipped label leaves out lines that do not fit.
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s shows all its lines (%d of %d): %s" % [tag, l.get_visible_line_count(), l.get_line_count(), l.text])
	if code in NO_SPACES:
		return
	for word in l.text.split(" ", false):
		var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		expect(w <= l.size.x + 1.0, "%s: the word %s fits (%d of %d)" % [tag, word, w, l.size.x])


func _check_screen(scene: Node, code: String, where: String, screen: String) -> void:
	_check(scene, code, where)
	var width: float = scene.get_viewport_rect().size.x
	var board_rect: Rect2 = scene.field_map.get_global_rect()
	expect(board_rect.position.x >= -1.0 and board_rect.end.x <= width + 1.0, "%s %s: the land is on screen" % [code, where])
	for g in [scene.next_btn]:
		if g.visible:
			var tall: float = g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 16.0, g.get_theme_font_size("font_size")).y
			expect(tall <= g.size.y - 2.0, "%s %s: the button holds its words (%d of %d): %s" % [code, where, tall, g.size.y, g.text])
	if not screen in PAGES:
		var height: float = scene.get_viewport_rect().size.y
		var s: Button = scene.place_btn
		var w: float = s.get_theme_font("font").get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.get_theme_font_size("font_size")).x
		var sign_box := s.get_theme_stylebox("normal")
		var inner: float = s.size.x - sign_box.get_margin(SIDE_LEFT) - sign_box.get_margin(SIDE_RIGHT)
		# A long name may stand on two lines; it is never cut off.
		var lines_tall: float = s.get_theme_font("font").get_multiline_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, inner, s.get_theme_font_size("font_size")).y
		var wrapped: bool = s.autowrap_mode != TextServer.AUTOWRAP_OFF and lines_tall <= s.size.y - sign_box.get_margin(SIDE_TOP) - sign_box.get_margin(SIDE_BOTTOM) + 0.5
		expect(not s.clip_text and (w <= inner + 0.5 or wrapped), "%s %s: the name of the map holds %s (%d of %d wide, %d of %d high)" % [code, where, s.text, w, inner, lines_tall, s.size.y])
		if code not in NO_SPACES:
			for word in s.text.split(" ", false):
				var word_wide: float = s.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, s.get_theme_font_size("font_size")).x
				expect(word_wide <= inner + 0.5, "%s %s: the word %s fits the name of the map (%d of %d)" % [code, where, word, word_wide, inner])
		expect(s.get_theme_font_size("font_size") >= 16, "%s %s: the name of the map is 16 px or more" % [code, where])
		_check_whole(scene.status, code, "%s %s: the sentence" % [code, where])
		expect(scene.frame.find_children("*", "ScrollContainer", true, false).is_empty() and scene.frame.get_combined_minimum_size().y <= height + 0.5, "%s %s: no scrolling to play (%d of %d)" % [code, where, scene.frame.get_combined_minimum_size().y, height])
		var foot: Control = scene.frame.find_child("Foot", true, false)
		expect(foot.get_global_rect().end.y <= height + 0.5 and scene.field_map.size.y >= 120.0, "%s %s: the foot is on the screen and the land has room" % [code, where])
		expect(scene.field_map.cell >= 44.0, "%s %s: the squares are at least 44 pt (%.1f)" % [code, where, scene.field_map.cell])
		for b in scene.field_map.buttons:
			expect(b.accessibility_name != "" and not b.accessibility_name.contains("%"), "%s %s: a square is named: %s" % [code, where, b.accessibility_name])


## The game reads i18n/strings.csv's translations, not the JSON: they must have been built from it.
func _built(code: String) -> void:
	var table := _table(code)
	var stale := english.keys().filter(func(k: String) -> bool: return I18n.t(k) != String(table.get(k, "")))
	expect(stale.is_empty(), "%s: i18n is built from its JSON (%d strings differ; run tools/i18n_build.py)" % [code, stale.size()])


## A word must come from one font, and each look of text has its own.
func _fonts_right(scene: Node, code: String) -> void:
	var title := "Alegreya-Variable.ttf"
	for pair in [[scene.f_title, title], [scene.f_ui, "SofiaSans-Variable.ttf"], [scene.f_ui_bold, "SofiaSans-Variable.ttf"]]:
		var file: String = (pair[0] as FontVariation).base_font.resource_path.get_file()
		expect(file == pair[1], "%s: %s is drawn with %s (got %s)" % [code, "titles" if pair[1] == title else "text", pair[1], file])


func _play_language(scene: Node, code: String) -> void:
	scene.pages._set_language(code)
	scene.pages.close()
	for i in 3:
		await process_frame
	if OS.get_name() != "macOS" and TranslationServer.get_locale() == "en" and code != "en":
		return  # no font for this script on a bare CI image: English by design
	expect(TranslationServer.get_locale() == code, "the picker switches to %s" % code)
	_built(code)
	_fonts_right(scene, code)
	_one_font_a_word(scene, code)
	_letters_drawn(scene, code)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			for screen in SCREENS:
				_open(scene, screen)
				Display.apply(scene)
				for i in 4:
					await process_frame
				_check_screen(scene, code, "%d%s %s" % [size.x, " large" if large else "", screen], screen)
				scene.pages.close()


func _run() -> void:
	Display.clear_saved()
	Save.write(Save.defaults())  # not the save of the test before
	_tables()
	var have := _have()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	if part == 0:
		_no_vietnamese(scene)
	for i_lang in have.size():
		if i_lang % PARTS == part:
			await _play_language(scene, have[i_lang])
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"],
			["zh_Hant_TW", "zh_Hant"], ["nn_NO", "nb"], ["iw_IL", "he"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "%s opens in %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	if part == PARTS - 1:
		_all_present()
	Display.set_large_text(false)
	Display.clear_saved()
	scene.pages._set_language("en")
	scene.pages.close()
	scene.queue_free()
	await process_frame
	print("checks=%d failures=%d part %d of %d, %d languages with a table of %d" % [checks, failures, part + 1, PARTS, have.size(), I18n.LANGS.size()])
	quit(1 if failures > 0 else 0)


## Every language of I18n.LANGS has its file. Fails until every translation has arrived.
func _all_present() -> void:
	for p in I18n.LANGS:
		expect(FileAccess.file_exists(_file(p[0])), "%s (%s) has its translation i18n/ui/%s.json" % [p[0], p[1], p[0]])
