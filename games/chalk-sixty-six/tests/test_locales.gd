extends "res://tests/harness.gd"
## The 36 languages (English and 35; no Vietnamese).
## Tables: every language file has every key of the English one and no other, with the same
## %d / %s marks in the same order, the same marks in braces and the same line breaks; the
## project registers a translation for each; the picker offers each plus "same as the device".
## On the real scene, in every language, at 375x667: the language is applied, the fonts can
## draw it, the note on the table is in that language and fits its three lines, the chips fit,
## and nothing passes the right edge on the table, the slate's pages and the help sheet.
## Fallback leak: a language whose table still equals the English one is reported as PENDING
## (printed, not failed): translating is a later step. Once a table is translated, at most 35%
## of it may equal the English and the play screen must not show English.
## A machine without a font for a script that comes from the device (Arabic, Hebrew, Hindi,
## Japanese, Korean, Thai) shows English by design; that is printed, and accepted only for those.
const I18n = preload("res://scripts/i18n.gd")
const Chalk = preload("res://scripts/chalk.gd")
const Words = preload("res://scripts/words.gd")
const Reasons = preload("res://scripts/reasons.gd")
const PENDING_SHARE := 0.9
const LEAK_SHARE := 0.35
const DEVICE_FONT := ["ar", "he", "hi", "ja", "ko", "th"]

var english: Dictionary = {}
var pending: Array = []
var fell_back: Array = []


func _table(code: String) -> Dictionary:
	var path := "res://i18n/ui/%s.json" % code
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _marks(text: String, pattern: String, sort: bool) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string(pattern).search_all(text):
		out.append(m.get_string())
	if sort:
		out.sort()
	return out


func _tables() -> void:
	english = _table("en")
	expect(english.size() >= 200, "the English table is there (%d strings)" % english.size())
	for key: String in english:
		expect(english[key] == key, "English is the master: the key is the text (%s)" % key.left(30))
	expect(I18n.LANGS.size() == 36, "36 languages are offered (%d)" % I18n.LANGS.size())
	var registered: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	expect(registered.size() == 36, "the project registers 36 translations (%d)" % registered.size())
	for p: Array in I18n.LANGS:
		var code: String = p[0]
		expect(not code.begins_with("vi"), "no Vietnamese (%s)" % code)
		expect(registered.has("res://i18n/strings.%s.translation" % code), "%s is registered in project.godot" % code)
		var t := _table(code)
		expect(not t.is_empty(), "%s has its file i18n/ui/%s.json" % [code, code])
		if t.is_empty():
			continue
		var missing: Array = []
		var differs: Array = []
		var same := 0
		for key: String in english:
			var value: Variant = t.get(key)
			if typeof(value) != TYPE_STRING or (value as String).strip_edges() == "":
				missing.append(key)
				continue
			var text: String = value
			if text == key:
				same += 1
			if _marks(text, "%0?\\d*[ds]", false) != _marks(key, "%0?\\d*[ds]", false) or _marks(text, "\\{[a-z_]+\\}", true) != _marks(key, "\\{[a-z_]+\\}", true) \
					or text.count("\n") != key.count("\n"):
				differs.append(key)
		expect(missing.is_empty(), "%s has every key; missing: %s" % [code, str(missing.slice(0, 3))])
		expect(differs.is_empty(), "%s keeps the marks and line breaks; differs: %s" % [code, str(differs.slice(0, 3))])
		expect(t.size() == english.size(), "%s has no unknown keys (%d against %d)" % [code, t.size(), english.size()])
		if code == "en":
			continue
		var share := float(same) / maxf(1.0, english.size())
		if share >= PENDING_SHARE:
			pending.append(code)
		else:
			expect(share <= LEAK_SHARE, "%s: at most %d%% of the table may equal the English (%d%%)" % [code, int(LEAK_SHARE * 100), int(share * 100)])
	expect(not FileAccess.file_exists("res://i18n/ui/vi.json"), "there is no Vietnamese table")
	for file in DirAccess.get_files_at("res://i18n/ui"):
		expect(I18n.is_known(file.get_basename()), "every table belongs to an offered language (%s)" % file)
	for pair in [["de_AT", "de"], ["de_DE", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"],
			["nn_NO", "nb"], ["iw_IL", "he"], ["vi_VN", "en"], ["vi", "en"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "a device set to %s gets %s (%s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	# The kits' own strings are in the table, so they are translated with everything else.
	for key2 in ["Share anonymous usage statistics", "Privacy policy"]:
		expect(english.has(key2), "the table holds the statistics kit's \"%s\"" % key2)


## Every string a script shows is in the English table, and the other way round.
func _complete() -> void:
	var out: Array = []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://tools/i18n_extract.py")], out, true)
	if code == -1 or out.is_empty() or not str(out[0]).contains("strings in the scripts"):
		print("NOTE: python is not on this machine's path: the table was not compared with the scripts here")
		return
	expect(code == 0, "the English table holds exactly the strings the scripts show: %s" % str(out[0]).strip_edges().left(300))


func _lines() -> Array:
	var out: Array = [Words.PROMPT_LEAD, Words.PROMPT_FOLLOW, Words.MUST_BEAT, Words.MUST_FOLLOW, Words.MUST_TRUMP, Words.HINT_SHOWN, Words.MARRIAGE_READY,
		Words.ASK_CLOSE, Words.ASK_CLAIM, Words.TALON_EMPTY]
	out.append_array(Words.COACH)
	var lines: Array = []
	for key: String in out:
		lines.append(I18n.t(key))
	for key2: String in Words.EVENT:
		var line := I18n.t(Words.EVENT[key2])
		# Lines with two marks name the computer player and a card; the longest card name is used.
		var filled := line
		if line.count("%s") == 2:
			filled = line % ["Franz", I18n.t("Queen of diamonds")]
		elif line.contains("%s"):
			filled = line % "Franz"
		lines.append(filled + " " + I18n.t(Words.PROMPT_FOLLOW))
	lines.append(I18n.t(Words.DRAW_ME) % I18n.t("Queen of diamonds") + " " + I18n.t(Words.PROMPT_LEAD))
	lines.append(I18n.t(Words.SEALED) % "0123abcd" + " " + I18n.t(Words.PROMPT_LEAD))
	return lines


func _language(main: Node, code: String) -> void:
	main.set_language(code)
	main.qa_mode("first")
	await settle(3)
	if TranslationServer.get_locale() == "en" and code != "en":
		expect(code in DEVICE_FONT, "%s is applied: its letters are bundled, so it may not fall back to English" % code)
		expect(Chalk.relink(), "%s: English is drawn after the fallback" % code)
		expect(main.settings["lang"] == code, "%s: the choice stays saved after the fallback" % code)
		fell_back.append(code)
		return
	expect(TranslationServer.get_locale() == code, "%s is applied (%s)" % [code, TranslationServer.get_locale()])
	expect(Chalk.relink(), "%s: the fonts can draw its text" % code)
	var t: Control = main.table
	expect(t.status.text == I18n.t(Words.PROMPT_LEAD) and t.status.text != "", "%s: the note is in the language's own words (%s)" % [code, t.status.text])
	if code != "en" and not pending.has(code):
		expect(t.status.text != Words.PROMPT_LEAD, "%s: the play screen does not show English" % code)
		expect(I18n.t(Words.YES_CLOSE) != Words.YES_CLOSE or I18n.t(Words.NOT_NOW) != Words.NOT_NOW, "%s: the buttons are translated" % code)
	var font: Font = t.status.get_theme_font("font")
	var px: int = t.status.get_theme_font_size("font_size")
	for line: String in _lines():
		var h := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, t.status.size.x, px).y
		expect(h <= t.status.size.y + 1.0, "%s: the note holds the line (%d px of %d): %s" % [code, int(h), int(t.status.size.y), line.left(50)])
	var chip_font := Chalk.sans(700)
	var room: float = t.actions.size.x
	var ask := chip_font.get_string_size(I18n.t(Words.YES_CLOSE), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + chip_font.get_string_size(I18n.t(Words.NOT_NOW), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 2 * 24.0 + 8.0
	var ask2 := chip_font.get_string_size(I18n.t(Words.YES_CLAIM), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + chip_font.get_string_size(I18n.t(Words.NOT_NOW), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 2 * 24.0 + 8.0
	expect(maxf(ask, ask2) <= room, "%s: the two answer chips fit the action row (%d px of %d)" % [code, int(maxf(ask, ask2)), int(room)])
	var width := canvas(main).x
	for screen in ["first", "result", "home", "settings", "tally", "pack", "help"]:
		await visit(main, screen)
		var wide: Array = []
		for node in shown(main):
			var c := node as Control
			if c.size.x > 0.0 and not (c is ScrollBar) and c.rotation == 0.0 and c.get_global_rect().end.x > width + 1.0:
				wide.append(describe(c))
		expect(wide.is_empty(), "%s, %s: nothing past the right edge; %s" % [code, screen, ", ".join(wide.slice(0, 3))])
		for sc in main.find_children("*", "ScrollContainer", true, false):
			expect(not ((sc as ScrollContainer).is_visible_in_tree() and (sc as ScrollContainer).get_h_scroll_bar().visible), "%s, %s: no sideways scrolling" % [code, screen])
	# A reason from the hint comes out whole in this language.
	var sentence := Reasons.sentence({"key": "keeps_marriage", "args": {"card": 4, "suit": 2}})
	expect(sentence != "" and not sentence.contains("{"), "%s: a hint's reason is a whole sentence: %s" % [code, sentence])


func run() -> void:
	label = "locales"
	watchdog_s = 500.0
	fresh()
	_tables()
	_complete()
	var main: Node = await launch(Vector2i(375, 667))
	for p: Array in I18n.LANGS:
		await _language(main, p[0])
	await visit(main, "languages")
	expect(main.slate.page.find_children("Lang_*", "Button", true, false).size() == 37, "the picker offers the device language and 36 languages")
	expect(main.slate.page.find_child("Lang_vi", true, false) == null, "and no Vietnamese")
	var german := main.slate.page.find_child("Lang_de", true, false) as Button
	expect(german != null and german.text == "Deutsch", "each under its own name")
	german.pressed.emit()
	await settle()
	expect(main.settings["lang"] == "de" and TranslationServer.get_locale() == "de", "a tap on Deutsch switches to German at once, offline")
	await quit_scene(main)
	main = await launch(Vector2i(375, 667))
	expect(main.settings["lang"] == "de" and TranslationServer.get_locale() == "de", "and the choice is kept for the next launch")
	main.set_language("")
	expect(main.settings["lang"] == "" and TranslationServer.get_locale() == I18n.device_locale(), "\"Same as the device\" follows the device again")
	await quit_scene(main)
	fresh()
	print("PENDING translation (tables still in English, leak check not applied): %d of 35: %s" % [pending.size(), ", ".join(pending)])
	print("NO DEVICE FONT on this machine (shown in English by design, not checked further): %d: %s" % [fell_back.size(), ", ".join(fell_back)])
