extends "res://tests/base.gd"
## Languages. Only English is built until the translations are written, so this checks the
## machinery: every string the scripts ask for is in i18n/ui/en.json and in the built table,
## the roster is English plus 35 with no Vietnamese, device languages map to it, each shipped
## table keeps the English marks, and with a stand-in language (longer than English) every
## visible word on every screen changes, which catches a string that skipped I18n.t().

const Words = preload("res://scripts/words.gd")
const STAND_IN := "§"


func run() -> void:
	var english: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	collected(english)
	tables(english)
	roster()
	await stand_in(english)


## What tools/i18n_extract.py collects must be what en.json holds.
func collected(english: Dictionary) -> void:
	var call := RegEx.create_from_string("I18n\\.t\\(\\s*\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.)*)\"(\\s*:)?")
	var found := {}
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		var source := FileAccess.get_file_as_string("res://scripts/" + file)
		for m in call.search_all(source):
			found[m.get_string(1)] = file
		var from := source.find("# i18n:begin")
		while from >= 0:
			var to := source.find("# i18n:end", from)
			for m in literal.search_all(source.substr(from, to - from)):
				if m.get_string(2) == "":
					found[m.get_string(1)] = file
			from = source.find("# i18n:begin", to)
	expect(found.size() > 150, "the scripts ask for their strings (%d)" % found.size())
	for key in found:
		expect(english.has(key), "en.json has '%s' (%s): run tools/i18n_extract.py" % [key, found[key]])
	var kit := load("res://scripts/telemetry/telemetry.gd")
	for key in [kit.SWITCH_LABEL, kit.SWITCH_DESCRIPTION, kit.PRIVACY_LABEL]:
		expect(english.has(key), "en.json has the statistics text '%s'" % key)
	for key in english:
		expect(english[key] == key, "English is its own key: %s" % key)
		expect(found.has(key) or key in [kit.SWITCH_LABEL, kit.SWITCH_DESCRIPTION, kit.PRIVACY_LABEL], "no stale string: %s" % key)


func tables(english: Dictionary) -> void:
	var paths: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	expect(paths.size() >= 1, "the built table is listed in project.godot")
	var marks := RegEx.create_from_string("\\{[a-z_]+\\}|%0?\\d*[ds]")
	for path in paths:
		var table := load(path) as Translation
		expect(table != null, "%s loads" % path)
		if table == null:
			continue
		expect(not table.locale.begins_with("vi"), "no Vietnamese table")
		for key in english:
			var value := String(table.get_message(key))
			expect(value != "", "%s translates '%s'" % [table.locale, key])
			var a := marks.search_all(value).map(func(m: RegExMatch) -> String: return m.get_string())
			var b := marks.search_all(key).map(func(m: RegExMatch) -> String: return m.get_string())
			a.sort()
			b.sort()
			expect(a == b, "%s keeps the marks of '%s'" % [table.locale, key])
	var shipped := paths.size()
	print("test_locales: languages=%d%s" % [shipped, " (translations pending)" if shipped < 36 else ""])
	var csv := FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	var head := csv.get_csv_line()
	expect(head[0] == "keys" and head[1] == "en", "strings.csv is keys then English")
	var rows := 0
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() >= 2:
			rows += 1
			expect(english.has(row[0]) and row[1] == row[0], "strings.csv row matches en.json: %s" % row[0])
	expect(rows == english.size(), "strings.csv is built from the current en.json (%d of %d)" % [rows, english.size()])


func roster() -> void:
	expect(I18n.LANGS.size() == 36 and I18n.LANGS[0][0] == "en", "English and 35 more (%d)" % I18n.LANGS.size())
	expect(not I18n.is_known("vi"), "no Vietnamese")
	var viet := RegEx.create_from_string("[ơưƠƯ\\x{1EA0}-\\x{1EF9}]")
	expect(viet.search(FileAccess.get_file_as_string("res://i18n/ui/en.json")) == null, "no Vietnamese text")
	for pair in [["en_US", "en"], ["vi_VN", "en"], ["vi", "en"], ["de_DE", "de"], ["es_ES", "es"], ["es_US", "es_MX"],
			["pt_PT", "pt"], ["pt_BR", "pt_BR"], ["fr_CA", "fr_CA"], ["fr_FR", "fr"], ["zh_CN", "zh_Hans"], ["zh_TW", "zh_Hant"],
			["zh-Hant-HK", "zh_Hant"], ["nn_NO", "nb"], ["iw_IL", "he"], ["in_ID", "id"], ["xx_YY", "en"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "%s shows %s (%s)" % [pair[0], pair[1], I18n.best_match(pair[0])])
	I18n.apply("vi")
	expect(not TranslationServer.get_locale().begins_with("vi"), "asking for Vietnamese follows the device instead")
	I18n.apply("ar")
	expect(I18n.direction() == Control.LAYOUT_DIRECTION_RTL, "Arabic runs right to left")
	I18n.apply("en")


## A made-up German: every key marked and a third longer.
func stand_in(english: Dictionary) -> void:
	# A shipped German would compete with the stand-in: it is set aside while this runs.
	var shipped: Array = []
	for path in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		var real := load(path) as Translation
		if real != null and real.locale == "de":
			shipped.append(real)
			TranslationServer.remove_translation(real)
	var table := Translation.new()
	table.locale = "de"
	for key in english:
		table.add_message(key, STAND_IN + key + " " + "m".repeat(int(String(key).length() * 0.25)))
	TranslationServer.add_translation(table)
	var plain := RegEx.create_from_string("^[^\\p{L}]*$")
	var names: Array = I18n.LANGS.map(func(p: Array) -> String: return p[1])
	for size in [PHONE, LARGE_PHONE]:
		fresh_save()
		await boot(size)
		app.game.settings["lang"] = "de"
		app.apply_settings()
		expect(TranslationServer.get_locale() == "de", "the stand-in language is on")
		app.screen.rebuild()
		var seen := [0]
		await tour(func(name: String) -> void:
			var missed := PackedStringArray()
			var off := PackedStringArray()
			for entry in worded():
				var c: Control = entry[0]
				var text := String(entry[1])
				var shown := text if text.contains(STAND_IN) else c.tr(text)
				seen[0] += 1
				if not shown.contains(STAND_IN) and plain.search(text) == null and not text in names:
					missed.append(text)
				var r := c.get_global_rect()
				if r.position.x < -1.0 or r.end.x > size.x + 1.0:
					off.append("%s %s" % [c.name, r])
			expect(missed.is_empty(), "%s %s: not translated: %s" % [size, name, "; ".join(missed.slice(0, 4))])
			expect(off.is_empty(), "%s %s: runs off with longer words: %s" % [size, name, "; ".join(off.slice(0, 3))]))
		expect(seen[0] > 150, "words were read (%d)" % seen[0])
		I18n.apply("en")
	TranslationServer.remove_translation(table)
	for real in shipped:
		TranslationServer.add_translation(real)
