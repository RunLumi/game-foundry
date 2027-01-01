extends SceneTree
## The 36 languages. Tables: every language file has every key, with the same %%d / %%s marks in
## the same order, the same {suit} / {n} marks and the same line breaks; the project registers
## all 36 and no Vietnamese. On the real scene, in every language: the language is applied,
## the words on the play screen fit (status band, button), nothing passes the screen edge at
## 375x667, and the fonts can draw the text. Fallback leak: a language whose table is still a
## copy of the English one is reported as PENDING (printed, not failed); once a table is
## translated, at most 35%% of it may equal the English and the play screen must not show
## English. Prints checks=N failures=M.
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
const PENDING_SHARE := 0.9
const LEAK_SHARE := 0.35
var checks := 0
var failures := 0

## Scripts whose letters come from the device's own fonts.
const DEVICE_FONT := ["ar", "he", "hi", "ja", "ko", "th"]
var fell_back: Array = []

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene

var english: Dictionary = {}
var pending: Array = []


func _table(code: String) -> Dictionary:
	var path := "res://i18n/ui/%s.json" % code
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _marks(text: String, pattern: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string(pattern).search_all(text):
		out.append(m.get_string())
	return out


func _tables() -> void:
	english = _table("en")
	expect(english.size() > 150, "the English table is there (%d strings)" % english.size())
	expect(I18n.LANGS.size() == 36, "36 languages are offered (%d)" % I18n.LANGS.size())
	var registered: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	expect(registered.size() == 36, "the project registers 36 translations (%d)" % registered.size())
	for p in I18n.LANGS:
		var code: String = p[0]
		expect(not code.begins_with("vi"), "no Vietnamese (%s)" % code)
		expect(registered.has("res://i18n/strings.%s.translation" % code), "%s is registered in project.godot" % code)
		var t := _table(code)
		expect(not t.is_empty(), "%s has its file i18n/ui/%s.json" % [code, code])
		if t.is_empty():
			continue
		var missing: Array = []
		var marks: Array = []
		var same := 0
		for key: String in english:
			var value: Variant = t.get(key)
			if typeof(value) != TYPE_STRING or (value as String).strip_edges() == "":
				missing.append(key)
				continue
			var text: String = value
			if text == english[key]:
				same += 1
			if _marks(text, "%0?\\d*[ds]") != _marks(english[key], "%0?\\d*[ds]") or _sorted(_marks(text, "\\{[a-z]+\\}")) != _sorted(_marks(english[key], "\\{[a-z]+\\}")) \
					or text.count("\n") != str(english[key]).count("\n"):
				marks.append(key)
		expect(missing.is_empty(), "%s has every key; missing: %s" % [code, str(missing.slice(0, 3))])
		expect(marks.is_empty(), "%s keeps the marks and line breaks; differs: %s" % [code, str(marks.slice(0, 3))])
		expect(t.size() == english.size(), "%s has no unknown keys (%d against %d)" % [code, t.size(), english.size()])
		if code == "en":
			continue
		var share := float(same) / maxf(1.0, english.size())
		if share >= PENDING_SHARE:
			pending.append(code)
		else:
			expect(share <= LEAK_SHARE, "%s: at most %d%% of the table may equal the English (%d%%)" % [code, int(LEAK_SHARE * 100), int(share * 100)])
	expect(not FileAccess.file_exists("res://i18n/ui/vi.json"), "there is no Vietnamese table")
	for pair in [["de_AT", "de"], ["pt_PT", "pt"], ["pt_AO", "pt_BR"], ["es_AR", "es_MX"], ["es_ES", "es"], ["zh_CN", "zh_Hans"], ["zh_Hant_TW", "zh_Hant"],
			["nn_NO", "nb"], ["iw_IL", "he"], ["vi_VN", "en"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "a device set to %s gets %s (%s)" % [pair[0], pair[1], I18n.best_match(pair[0])])


func _sorted(list: Array) -> Array:
	var out := list.duplicate()
	out.sort()
	return out


## The bundled Chinese fonts hold every character of their tables.
func _chinese() -> void:
	for pair in [["zh_Hans", "res://fonts/NotoSansSC-Train.ttf"], ["zh_Hant", "res://fonts/NotoSansTC-Train.ttf"]]:
		expect(ResourceLoader.exists(pair[1]), "%s is bundled" % pair[1])
		if not ResourceLoader.exists(pair[1]):
			continue
		var font: Font = load(pair[1])
		var lost := ""
		for value: String in _table(pair[0]).values():
			for i in value.length():
				var c := value.unicode_at(i)
				if c > 0x2E80 and not font.has_char(c) and not lost.contains(String.chr(c)):
					lost += String.chr(c)
		expect(lost == "", "%s draws every Chinese character of %s; missing: %s (rerun tools/make_cjk_fonts.py)" % [pair[1].get_file(), pair[0], lost.left(20)])


func _fits(main: Node, code: String) -> void:
	var font := Fonts.text(520)
	var band: float = main.stage.column().size.x - 40.0
	var lines: Array = []
	for key in ["Your lead.", "Beat it, or take.", "They take. Add a card, or pass.", "Add a card, or call it beaten.", "That card does not beat it.",
			"Only a rank that is on the table.", "Tap the card it should beat.", "The last bout: taken.", "The last bout: beaten.", "You are the fool. Tea is on you.",
			"Nobody is the fool. A draw."] + Words.WHY.values():
		lines.append(I18n.t(key))
	for key in ["Berth %d attacks.", "Berth %d adds a card.", "Berth %d beats it.", "Berth %d takes.", "Berth %d passes it on.", "Berth %d picks up.", "Berth %d is the fool."]:
		lines.append((I18n.t(key) % 23) + " " + I18n.t("They take. Add a card, or pass."))
	for text: String in lines:
		var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, band, 17).y
		expect(h <= font.get_height(17) * 3.0 + 6.0, "%s: the status line fits three lines: %s" % [code, text])
	for key in Words.COACH:
		var h := font.get_multiline_string_size(I18n.t(key), HORIZONTAL_ALIGNMENT_LEFT, band - 90.0, 17).y
		expect(h <= font.get_height(17) * 4.0 + 6.0, "%s: the coach line fits beside Got it: %s" % [code, I18n.t(key)])
	var button: Button = main.stage.main_btn
	var bfont := button.get_theme_font("font")
	for key in ["Take", "Beaten", "Pass", "Next hand"]:
		var w := bfont.get_string_size(I18n.t(key), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		expect(w <= main.stage.column().size.x - 2.0 * (12.0 + 50.0 + 12.0) - 24.0, "%s: '%s' fits the main button (%d px)" % [code, I18n.t(key), int(w)])


func _language(main: Node, code: String) -> void:
	main.set_language(code)
	main.qa_mode("mid")
	for i in 3: await process_frame
	if TranslationServer.get_locale() == "en" and code != "en":
		# A machine without a font for this script (a bare CI image): English by design, and
		# only for scripts that come from the device. Latin, Cyrillic, Greek and Chinese are bundled.
		expect(code in DEVICE_FONT, "%s is applied: its letters are bundled, so it may not fall back to English" % code)
		expect(Fonts.relink(), "%s: English is drawn after the fallback" % code)
		expect(main.data["lang"] == code, "%s: the choice stays saved after the fallback" % code)
		fell_back.append(code)
		return
	expect(TranslationServer.get_locale() == code, "%s is applied (%s)" % [code, TranslationServer.get_locale()])
	expect(Fonts.relink(), "%s: the fonts can draw its text" % code)
	var status: String = main.stage.status.text
	expect(status == I18n.t("Beat it, or take.") and status != "", "%s: the status line is in the language's own words" % code)
	if code != "en" and not pending.has(code):
		expect(status != "Beat it, or take.", "%s: the play screen does not show English" % code)
		expect(I18n.t("Take") != "Take" or I18n.t("Beaten") != "Beaten", "%s: the main button is translated" % code)
	_fits(main, code)
	var width: float = main.get_viewport().get_visible_rect().size.x
	for key in ["", "ticket", "help", "punched"]:
		if key != "":
			main.open_page(key)
			for i in 2: await process_frame
		var host: Node = main.stage if key == "" else main.pages[key]
		var wide: Array = []
		for node in host.find_children("*", "Control", true, false):
			var c := node as Control
			if c.is_visible_in_tree() and c.size.x > 0.0 and not (c is ScrollBar) and c.get_global_rect().end.x > width + 1.0:
				wide.append("%s %s" % [c.get_class(), c.name])
		expect(wide.is_empty(), "%s, %s: nothing past the right edge; %s" % [code, "play screen" if key == "" else key, ", ".join(wide.slice(0, 3))])
		if key != "":
			main.pages[key].close()


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	_tables()
	_chinese()
	root.size = Vector2i(375, 667)
	var main := _scene()
	for i in 4: await process_frame
	for p in I18n.LANGS:
		await _language(main, p[0])
	expect(main.pages["ticket"].find_children("Lang_*", "Button", true, false).size() == 37, "the Ticket offers the device language and 36 languages")
	main.set_language("")
	main.queue_free()
	await process_frame
	Save.clear()
	print("PENDING translation (tables still in English, leak check not applied): %d of 35: %s" % [pending.size(), ", ".join(pending)])
	print("NO DEVICE FONT on this machine (shown in English by design, not checked further): %d: %s" % [fell_back.size(), ", ".join(fell_back)])
	_done()
