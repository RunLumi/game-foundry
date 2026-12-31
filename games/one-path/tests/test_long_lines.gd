extends "res://tests/base.gd"
## Every sentence the line under the board can say, in every language, takes two lines at most on
## the narrowest phone, with normal and with Larger text, and never gets smaller than normal text.
## What does not fit is cut after its first sentence, never in the middle.
const I18n = preload("res://scripts/i18n.gd")
const NORMAL := 17
const SENTENCES := ["No line joins these two dots.", "That line is lit already.", "That line only goes the other way.",
	"No free line is left here. Go back a step.", "From here some lines stay dark. Go back.",
	"Put your finger on a dot and draw along the lines.", "Light every line once. You may pass a dot again.",
	"Slide back along the last line to put it out.",
	"Where you start matters. A dot with an odd number of lines is a start or an end.",
	"An arrow goes one way only. A double line is lit twice.", Hints.START_ANY, Hints.START_ODD, Hints.START_THIS,
	Hints.WRONG_START, Hints.GO_BACK, Hints.ONLY, Hints.FREE, Hints.CUT, Hints.WAIT, Hints.STARTED, Hints.STEPPED]


func run() -> void:
	var g := await open_game()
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
			for text in SENTENCES:
				var whole := I18n.t(text)
				g._say(whole)
				expect(whole.begins_with(g.status_label.text) and g.status_label.accessibility_name == whole, "%s: the line is the sentence or its first part" % lang)
				if g.status_label.text != whole:
					cut[lang] = int(cut.get(lang, 0)) + 1
				var lines: int = g.status_label.get_line_count()
				var px: int = g.status_label.get_theme_font_size("font_size")
				expect(lines <= 2 and px >= NORMAL, "%s%s: %d lines at %d px: %s" % [lang, " large" if large else "", lines, px, whole])
	print("  shortened to the first sentence (of %d, both sizes): %s" % [SENTENCES.size() * 2, cut])
	Display.set_large_text(false)
	g.set_language("")
	await close_game(g)
