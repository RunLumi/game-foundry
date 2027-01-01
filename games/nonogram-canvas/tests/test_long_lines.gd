extends "res://tests/base.gd"
## Every sentence the line under the board can say, in every language, takes two lines at most on
## the narrowest phone, with normal and with Larger text, and never gets smaller than normal text.
## What does not fit is cut after its first sentence, never in the middle.
const I18n = preload("res://scripts/i18n.gd")
const NORMAL := 17
const SENTENCES := ["The 5 means: five squares side by side. Paint the whole row.", "Good. Every number is a stretch of painted squares.",
	"The picture is done.", "The ringed squares are not right. Press again to clear them.", "Cleared. Go on from here.",
	"Painted. Go on from here.", "Marked. Go on from here.", "Lines done: %d of %d",
	"Row %d: the numbers fit in only one way.", "Column %d: the numbers fit in only one way.",
	"Row %d: wherever the %d goes, it covers these squares.", "Column %d: wherever the %d goes, it covers these squares.",
	"Row %d: these squares are painted whichever way the numbers go.", "Column %d: these squares are painted whichever way the numbers go.",
	"Row %d: no number reaches these squares. They stay empty.", "Column %d: no number reaches these squares. They stay empty."]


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
				var whole := I18n.t(text) % ([15, 10] if text.count("%d") == 2 else [15]) if text.contains("%d") else I18n.t(text)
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
