extends "res://tests/base.gd"
## Every sentence the line under the board can say, in every language, takes two lines at most on
## the narrowest phone, with normal and with Larger text, and never gets smaller than normal text.
## What does not fit is cut after its first sentence, never in the middle.
const I18n = preload("res://scripts/i18n.gd")
const NORMAL := 17


func _sentences() -> Array:
	var out: Array = ["Two queens stand in the same row.", "Two queens stand in the same column.", "Two queens stand on the same color.",
		"Two queens touch.", "Tap a square.", "A cross means: no queen here. Tap it again for a queen.",
		"One queen in every row, every column and every color.", "Queens never touch, not even at a corner.",
		"Draw a finger across squares to cross out several.", "This queen does not belong here.", "This cross is wrong: a queen goes here.",
		"A queen goes here.", "Crosses mark the squares that are out."]
	for table in [Hints.SINGLE, Hints.CUT, Hints.INSIDE, Hints.PAIR, Hints.TRIPLE]:
		out.append_array(table.values())
	return out


func run() -> void:
	var g := await open_game()
	var english := _sentences()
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
