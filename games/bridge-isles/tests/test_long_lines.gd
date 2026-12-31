extends "res://tests/base.gd"
## Every sentence the line under the board can say, in every language, takes two lines at most on
## the narrowest phone, with normal and with Larger text, and never gets smaller than normal text.
## What does not fit is cut after its first sentence, never in the middle.
const I18n = preload("res://scripts/i18n.gd")
const NORMAL := 17


func _sentences() -> Array:
	var out: Array = Hints.REASONS.values()
	out.append_array(["One bridge is enough here.", "This bridge does not belong here.",
		"This buoy is wrong: a second bridge goes here.", "This buoy is wrong: a bridge goes here.",
		"The step is made.", "The buoy means: no second bridge here.", "The buoy means: no bridge here.",
		"Another bridge is in the way.", "This island has too many bridges.",
		"Every number is right, but not all islands are joined.", "Draw a finger from one island to the next.",
		"The number says how many bridges an island gets.", "Two islands can have one bridge between them, or two.",
		"At the end one can walk from every island to every other."])
	return out


func run() -> void:
	var g := await open_game()
	var english := _sentences()
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	for text in english:
		expect(table.has(text), "the sentence is in the string table: %s" % text)
	var cut := {}
	for pair in I18n.offered():
		var lang: String = pair[0]
		g.set_language(lang)
		g.relocalize()
		if lang != "en" and TranslationServer.get_locale() == "en":
			continue  # no font on this machine
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(g)
			await settle(2)
			for text in english:
				var whole := I18n.t(text)
				g._say(whole)
				expect(whole.begins_with(g.status_label.text) and g.status_label.accessibility_name == whole, "%s: the line is the sentence or its first part" % lang)
				if g.status_label.text != whole:
					cut[lang] = int(cut.get(lang, 0)) + 1
				var lines: int = g.status_label.get_line_count()
				var px: int = g.status_label.get_theme_font_size("font_size")
				expect(lines <= 2 and px >= NORMAL, "%s%s: %d lines at %d px: %s" % [lang, " large" if large else "", lines, px, I18n.t(text)])
	print("  shortened to the first sentence (of %d, both sizes): %s" % [english.size() * 2, cut])
	expect(not cut.has("en"), "nothing is shortened in English")
	Display.set_large_text(false)
	g.set_language("")
	await close_game(g)
