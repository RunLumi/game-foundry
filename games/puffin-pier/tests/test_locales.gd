extends SceneTree
## Every shipped language on the real scene (languages with a file in i18n/ui/, read from the folder):
## complete tables with the same placeholders in the same order, no English left over except the words in
## SAME_OK, and a font for every letter; each word drawn by one font (titles DelaGothic-Pier, text
## Mulish-Variable, Greek text Commissioner-Greek); nothing past its box or the screen, targets of 44 pt,
## no scrolling to play. The screens: the play screen in each state of words.gd, the won state, the
## menu, the "?" sheet, the pier and the languages, at 375x667 and 414x896, Larger text off and on.
## The last part also checks that every language of I18n.LANGS has its file: that fails until the
## translations arrive. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const Sheets = preload("res://scripts/sheets.gd")

const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
## Screens that are taller than the play screen and may scroll.
const SHEETS := ["menu", "help", "pier", "languages"]
const SCREENS := ["launch", "wait", "mid", "goal", "replay", "two", "win", "lost", "menu", "help", "pier", "languages"]
## Words that are the same as English in some languages, and names.
const SAME_OK := ["Menu", "Automatic", "Restore", "Puffin Pier", "Support", "Backup", "Dusk", "Copy", "Pier", "Stop", "Vibration"]  # the same word in some languages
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
	expect(I18n.LANGS.size() > 30, "more than 30 languages (%d)" % I18n.LANGS.size())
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
	var lit := RegEx.create_from_string("(?:(?:\\btr|I18n\\.t)\\(|heading\\(v, |switch_row\\(v, \"[A-Za-z]+\", )\"([^\"]+)\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in lit.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				expect(english.has(m.get_string(1)), "%s: \"%s\" is in en.json" % [file, m.get_string(1)])
	# Strings kept in tables and passed through I18n.t() by name.
	var named: Array = Sheets.PACE_TEXT.values() + Sheets.HELP_TEXT.values() + Sheets.LOOK_TEXT.values() + Words.TITLES
	for step in HelpSheet.STEPS:
		named.append(step[1])
	for row in HelpSheet.KEY:
		named.append(row[1])
	named.append_array(HelpSheet.NOTES)
	for s in named:
		expect(english.has(s), "\"%s\" is in en.json" % s)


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
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or scene.fx_layer.is_ancestor_of(c):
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
			if not code in ["ja", "ko", "th", "zh_Hans", "zh_Hant"]:
				var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				expect(w <= room + 1.0, "%s: the word %s fits (%d of %d)" % [tag, word, w, room])
	# Chinese comes from the bundled fonts, so it must be drawn on every system. The other languages' own
	# names in the language list come from the device; a CI machine has no Korean or Hindi font.
	var others_name := I18n.LANGS.any(func(p: Array) -> bool: return p[1] == text and p[0] != code)
	if OS.get_name() == "macOS" or (code.begins_with("zh") and not others_name):
		for i in text.length():
			var ch := text.unicode_at(i)
			if ch > 0x20 and not font.has_char(ch) and not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch)):
				expect(false, "%s: no font draws U+%04X" % [tag, ch])
				return


func _open(scene: Node, screen: String) -> void:
	match screen:
		"launch":
			scene.open_table(0, false, true)
		"replay":
			scene.qa_mode("goal")
			scene.on_replay()
		"menu":
			scene.sheets.open_menu()
		"help":
			scene.sheets.open_help()
		"pier":
			scene.sheets.open_pier()
		"languages":
			scene.sheets.open_languages()
		_:
			scene.qa_mode(screen)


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
	for i_lang in have.size():
		if i_lang % PARTS != part:
			continue
		var code: String = have[i_lang]
		scene.sheets._set_language(code)
		scene.sheets.close_sheets()
		for i in 3:
			await process_frame
		if OS.get_name() != "macOS" and TranslationServer.get_locale() == "en" and code != "en":
			continue  # no font for this script on a bare CI image: English by design
		expect(TranslationServer.get_locale() == code, "the picker switches to %s" % code)
		_one_font_a_word(scene, code)
		_letters_drawn(scene, code)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				for screen in SCREENS:
					_open(scene, screen)
					Display.apply(scene)
					for i in 3:
						await process_frame
					var where := "%d%s %s" % [size.x, " large" if large else "", screen]
					_check(scene, code, where)
					var view_rect: Rect2 = scene.view.get_global_rect()
					expect(view_rect.position.x >= -1.0 and view_rect.end.x <= scene.get_viewport_rect().size.x + 1.0, "%s %s: the table is on screen" % [code, where])
					var title: Label = scene.title_label
					var wide := title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
					expect(wide <= title.size.x + 1.0, "%s %s: the title is whole (%d of %d)" % [code, where, wide, title.size.x])
					if not screen in SHEETS:
						expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s %s: no scrolling to play" % [code, where])
					scene.sheets.close_sheets()
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"],
			["zh_Hant_TW", "zh_Hant"], ["nn_NO", "nb"], ["iw_IL", "he"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "%s opens in %s (got %s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	if part == PARTS - 1:
		_all_present()
	Display.set_large_text(false)
	Display.clear_saved()
	scene.sheets._set_language("en")
	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	print("locales checks=%d failures=%d part %d of %d, %d languages with a table of %d" % [checks, failures, part + 1, PARTS, have.size(), I18n.LANGS.size()])
	quit(1 if failures > 0 else 0)


## Every language of I18n.LANGS has its file. Fails until every translation has arrived.
func _all_present() -> void:
	for p in I18n.LANGS:
		expect(FileAccess.file_exists(_file(p[0])), "%s (%s) has its translation i18n/ui/%s.json" % [p[0], p[1], p[0]])
