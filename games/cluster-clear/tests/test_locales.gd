extends "res://tests/harness.gd"
## The 36 languages (English and 35; no Vietnamese).
## Tables: every language file has every key of the English one and no other, with the same
## marks in braces and line breaks, and the built translations say what the files say.
## On the real scene, in every language this machine can draw, on the screens with the most
## words, at 375x667 with and without Larger text: nothing outside the window or squeezed and
## no English where the language differs. A device with no fonts for a script (as the Linux CI
## image has none) shows English and keeps the saved choice.

const I18n = preload("res://scripts/i18n.gd")

const DEVICE_FONT := ["ar", "he", "hi", "ja", "ko", "th"]
const STATES := ["fresh", "choice", "way", "stuck", "end", "home", "shore", "help", "settings"]
const SIZE := Vector2i(375, 667)

var english: Dictionary = {}


func _table(code: String) -> Dictionary:
	var path := "res://i18n/ui/%s.json" % code
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func _marks(text: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("\\{[a-z]+\\}").search_all(text):
		out.append(m.get_string())
	out.sort()
	return out


func run() -> void:
	label = "locales"
	watchdog_s = 900.0
	_tables()
	fresh()
	var drawn := 0
	for entry in I18n.LANGS:
		var code: String = entry[0]
		if code == "en":
			continue
		for large in [false, true]:
			var shown := await _screens(code, large)
			if shown and not large:
				drawn += 1
	# Latin, Greek and Cyrillic come with the game's own two fonts, Chinese with its bundled
	# ones; the six other scripts need the device's fonts.
	expect(drawn >= 35 - DEVICE_FONT.size(), "the languages are drawn (%d of 35)" % drawn)
	await _no_device_fonts()


func _tables() -> void:
	english = _table("en")
	expect(english.size() >= 60, "the English table is there (%d strings)" % english.size())
	for key: String in english:
		expect(english[key] == key, "English is the master: %s" % key.left(30))
	expect(I18n.LANGS.size() == 36, "36 languages are known")
	var registered: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	expect(registered.size() == 36, "the project registers 36 translations (%d)" % registered.size())
	expect(DirAccess.get_files_at("res://i18n/ui").size() == 36, "36 language files")
	for entry in I18n.LANGS:
		var code: String = entry[0]
		expect(not code.to_lower().begins_with("vi"), "no Vietnamese (%s)" % code)
		var t := _table(code)
		expect(t.size() == english.size(), "%s has the same number of strings" % code)
		var built: Translation = load("res://i18n/strings.%s.translation" % code)
		var bad: Array = []
		var same := 0
		for key: String in english:
			var value: Variant = t.get(key)
			if not value is String or (value as String).strip_edges() == "" or _marks(value) != _marks(key) \
					or (value as String).count("\n") != key.count("\n"):
				bad.append(key)
			elif String(built.get_message(key)) != value:
				bad.append("not built: " + key)
			elif value == key:
				same += 1
		expect(bad.is_empty(), "%s: %s" % [code, str(bad.slice(0, 3))])
		expect(code == "en" or same <= english.size() / 4, "%s is translated (%d the same as English)" % [code, same])


## False when this machine cannot draw the language, which then shows English.
func _screens(code: String, large: bool) -> bool:
	var table := _table(code)
	for state_name in STATES:
		fresh()
		Display.set_large_text(large)
		var s := State.new()
		s.lang = code
		s.save()
		var main := await launch(SIZE)
		if TranslationServer.get_locale() != code:
			expect(code in DEVICE_FONT, "%s can be drawn with the game's own fonts" % code)
			await drop(main)
			return false
		main.qa_mode(state_name)
		await settle(5)
		var where := "%s %s%s" % [code, state_name, " large" if large else ""]
		_fits(main, Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size)), where)
		if not large:
			_no_english(main, table, where)
		await drop(main)
	return true


func _fits(node: Node, view: Rect2, where: String) -> void:
	if node is Control:
		var control := node as Control
		if not control.visible or control.name == "Shield":
			return
		if control is ScrollContainer:
			# What is inside scrolls; it must not be wider than the window.
			for child in control.get_children():
				if child is Control and child.visible and not child is ScrollBar:
					expect(child.get_combined_minimum_size().x <= control.size.x + 1.0, "%s: the scroll is too wide" % where)
			_fits_width(control, view, where)
			return
		if control is Label or control is Button:
			var rect := control.get_global_rect()
			expect(view.grow(1.0).encloses(rect), "%s: %s '%s' leaves the window %s" % [where, control.name, str(control.get("text")).left(30), str(rect)])
			var need := control.get_combined_minimum_size()
			expect(control.size.x + 1.0 >= need.x and control.size.y + 1.0 >= need.y, "%s: %s is squeezed" % [where, control.name])
	for child in node.get_children():
		_fits(child, view, where)


func _fits_width(node: Node, view: Rect2, where: String) -> void:
	if node is Control:
		var control := node as Control
		if not control.visible:
			return
		if control is Label or control is Button:
			var rect := control.get_global_rect()
			expect(rect.position.x >= view.position.x - 1.0 and rect.end.x <= view.end.x + 1.0,
				"%s: %s '%s' is wider than the window" % [where, control.name, str(control.get("text")).left(30)])
	for child in node.get_children():
		_fits_width(child, view, where)


func _no_english(node: Node, table: Dictionary, where: String) -> void:
	var shown: Array = []
	texts(node, shown)
	for control in shown:
		var text := String(control.text)
		if table.has(text) and table[text] != text:
			# Auto-translated controls keep the English key; Godot shows the translation.
			if control.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
				expect(false, "%s: '%s' is left in English" % [where, text])


func _no_device_fonts() -> void:
	I18n.no_device_fonts = true
	P.forget_fonts()
	I18n._device_for = ""
	for code in ["zh_Hans", "zh_Hant", "ru", "el", "ja", "ar"]:
		fresh()
		var s := State.new()
		s.lang = code
		s.save()
		var main := await launch(SIZE)
		if code in DEVICE_FONT:
			expect(TranslationServer.get_locale() == "en" and main.state.lang == code,
				"%s shows English on a device without its letters and keeps the choice" % code)
		else:
			expect(TranslationServer.get_locale() == code, "%s is drawn with the game's fonts" % code)
		await drop(main)
	I18n.no_device_fonts = false
	P.forget_fonts()
	I18n._device_for = ""
