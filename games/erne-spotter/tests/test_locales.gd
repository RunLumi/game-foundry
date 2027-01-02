extends SceneTree
## Every shipped language on the real scene: complete tables with the same placeholders in the
## same order, no English left behind, a font for every letter, and no text or button past its box
## or the screen on the play screen and every sheet, at 375x667 (Larger text off and on) and 414x896.
## Words and clues are English in every language. Vietnamese is not shipped.
## Prints checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Words = preload("res://scripts/words.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const SCREENS := ["first", "mid", "wrong", "done", "guide", "words", "help", "settings"]
## The game's name and words that are the same in some languages.
const SAME_OK := ["%d letters · %s", "Vibration", "Erase", "Myths", "Met", "Sound", "Marks", "Back", "Help", "Settings", "Found", "Spotted", "Known", "Why?"]
## Scripts no bundled font draws: a system without a font for them shows English instead.
const DEVICE_ONLY := ["ar", "he", "hi", "th", "ja", "ko"]
const NO_SPACES := ["ja", "th", "zh_Hans", "zh_Hant", "ko"]
const PARTS := 3
var part := 0
var checks := 0
var failures := 0
var english: Dictionary = {}
var reported := {}
var rx := RegEx.create_from_string("%[ds]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		push_error("locale gate watchdog")
		quit(1))
	call_deferred("_run")


func _marks(text: String) -> Array:
	return rx.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())


func _table(code: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/%s.json" % code))


func _codes() -> Array:
	return I18n.LANGS.map(func(p: Array) -> String: return p[0])


func _tables() -> void:
	expect(I18n.LANGS.size() == 36, "36 languages (%d)" % I18n.LANGS.size())
	for code in _codes():
		var t := _table(code)
		expect(not t.is_empty(), "%s: the table reads" % code)
		for key in english:
			var v := String(t.get(key, ""))
			expect(v != "", "%s translates: %s" % [code, key])
			expect(_marks(v) == _marks(key), "%s keeps placeholders in order: %s" % [code, key])
			expect(v.count("{context}") == String(key).count("{context}"), "%s keeps the clue once: %s" % [code, key])
			expect(not v.contains("|"), "%s: no stray context mark: %s" % [code, key])
			if code != "en":
				expect(v != key or key in SAME_OK, "%s is not English: %s" % [code, key])
		for key in t:
			expect(english.has(key), "%s has no key that English lacks: %s" % [code, key])
	# A new string in code must reach the table, or it would show in English everywhere.
	var lit := RegEx.create_from_string("(?:I18n\\.t\\(|icon_button\\(\"[a-z]*\", |_button\\(content, |_switch\\(card, \"[A-Za-z]+\", |_label\\([a-z]+, )\"([^\"%]+)\"")
	var found := 0
	var sources := ""
	for dir in ["res://scripts", "res://scripts/kit", "res://scripts/telemetry"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				var source := FileAccess.get_file_as_string(dir + "/" + file)
				sources += source
				if dir == "res://scripts":
					for m in lit.search_all(source):
						found += 1
						expect(english.has(m.get_string(1)), "%s: \"%s\" is in en.json" % [file, m.get_string(1)])
	expect(found >= 30, "the strings in the scripts were found (%d)" % found)
	for name_ in Words.HABITATS.values() + Nudges.DUE:
		expect(english.has(name_), "\"%s\" is in en.json" % name_)
	for key in english:
		expect(sources.contains("\"%s\"" % key), "a script says \"%s\"" % key)
	for file in DirAccess.get_files_at("res://i18n/ui") + DirAccess.get_files_at("res://i18n"):
		expect(not file.begins_with("vi.") and not file.begins_with("vi_") and not file.contains(".vi."), "no Vietnamese file (%s)" % file)
	expect(I18n.best_match("vi_VN") == "en", "a device set to Vietnamese shows English")
	expect(I18n.best_match("zh_TW") == "zh_Hant" and I18n.best_match("es_MX") == "es_MX" and I18n.best_match("pt_PT") == "pt", "the device's language is matched")


func _check(app, code: String, where: String) -> void:
	var width: float = app.get_viewport_rect().size.x
	var height: float = app.get_viewport_rect().size.y
	var under: Node = app.sheets.layer if app.sheets.is_open() else app.frame
	for node in under.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar:
			continue
		var tag := "%s %s: %s" % [code, where, c.name]
		if c is Label or c is Button:
			tag = "%s %s: \"%s\"" % [code, where, c.atr(c.text).left(30)]
		if c is Label or c is BaseButton or c is PanelContainer:
			var r := c.get_global_rect()
			expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (%d..%d of %d)" % [tag, r.position.x, r.end.x, width])
			if not app.sheets.is_open():
				expect(r.end.y <= height + 1.0, "%s stays above the foot (%d of %d)" % [tag, r.end.y, height])
			expect(c.get_minimum_size().x <= c.size.x + 1.0, "%s fits its box" % tag)
		if c is BaseButton and not c.disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			expect(c.size.y >= 43.0 and c.size.x >= 43.0, "%s is at least 44 pt (%dx%d)" % [tag, c.size.x, c.size.y])
		if c is Button and not c is CheckButton and c.text != "" and not code in NO_SPACES:
			var font := c.get_theme_font("font")
			var px := c.get_theme_font_size("font_size")
			var box := c.get_theme_stylebox("disabled" if c.disabled else "normal")
			var room := c.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
			for word in c.atr(c.text).split(" ", false):
				for piece in word.split("\n", false):
					var w := font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					expect(w <= room + 1.0, "%s: the word %s fits (%d of %d)" % [tag, piece, w, room])
	if not app.sheets.is_open():
		expect(app.clue_label.get_line_count() <= 3, "%s %s: the clue fits (%d lines)" % [code, where, app.clue_label.get_line_count()])
		expect(app.meta_label.get_line_count() <= 2, "%s %s: the line above the clue fits (%d lines): %s" % [code, where, app.meta_label.get_line_count(), app.meta_label.text])


func _run() -> void:
	english = _table("en")
	var codes := _codes()
	if part == 0:
		_tables()
	var mine: Array = []
	for i in codes.size():
		if i % PARTS == part:
			mine.append(codes[i])
	for code in mine:
		for f in ["user://notebook.json", "user://notebook.json.tmp"]:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		Display.clear_saved()
		root.size = SIZES[0]
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		for i in 3:
			await process_frame
		app.data["lang"] = code
		app.rebuild()
		await process_frame
		var shown := TranslationServer.get_locale()
		if code in DEVICE_ONLY and shown.begins_with("en"):
			print("note: no font here for %s; English shown" % code)
			app.queue_free()
			await process_frame
			continue
		expect(shown.begins_with(code.get_slice("_", 0)), "%s: the language takes hold (%s)" % [code, shown])
		# The words are English: the keys, the clue row and the grid read left to right everywhere.
		var a: Control = app.find_child("Key_A", true, false)
		var b: Control = app.find_child("Key_B", true, false)
		var c: Control = app.find_child("Key_C", true, false)
		expect(b.global_position.x < c.global_position.x and a.global_position.y < b.global_position.y, "%s: vowels above, B left of C" % code)
		expect(app.find_child("PreviousWord", true, false).global_position.x < app.find_child("NextWord", true, false).global_position.x, "%s: previous is on the left" % code)
		expect(app.grid_view.layout_direction == Control.LAYOUT_DIRECTION_LTR and app.clue_label.text_direction == Control.TEXT_DIRECTION_LTR, "%s: the words read left to right" % code)
		app.sheets.open_help()
		for i in 3:
			await process_frame
		var samples: Array = app.sheets.layer.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.disabled and x.text == "R")
		var firsts: Array = app.sheets.layer.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.disabled and x.text == "E")
		expect(not samples.is_empty() and not firsts.is_empty() and firsts[0].global_position.x < samples[0].global_position.x, "%s: the sample word on the help sheet is spelled ERN, not backwards" % code)
		app.sheets._drop()
		var table := _table(code)
		for key in english:
			var v := String(table.get(key, ""))
			expect(I18n.renders(app.f_ui, v), "%s: every letter of \"%s\" is drawn" % [code, v.left(36)])
		# Larger text is tried on the small phone, where it is tightest.
		for view in [[SIZES[0], false], [SIZES[0], true], [SIZES[1], false]]:
				var size: Vector2i = view[0]
				var large: bool = view[1]
				root.size = size
				Display.set_large_text(large)
				for screen in SCREENS:
					app.sheets._drop()
					OS.set_environment("QLANG", code)
					app.qa_mode(screen + ("+bigtext" if large else ""))
					for i in 3:
						await process_frame
					_check(app, code, "%s %dx%d%s" % [screen, size.x, size.y, " large" if large else ""])
		root.size = SIZES[0]
		app.sheets.open_language()
		for i in 3:
			await process_frame
		_check(app, code, "languages")
		app.sheets._drop()
		app.queue_free()
		await process_frame
		await process_frame
	Display.clear_saved()
	print("checks=%d failures=%d part=%d languages=%d" % [checks, failures, part, mine.size()])
	quit(1 if failures else 0)
