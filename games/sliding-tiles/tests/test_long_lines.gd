extends "res://tests/base.gd"
## Every sentence the line under the board can say, in every shipped language, takes two rows at most on
## the narrowest phone, in normal and Larger text, and never gets smaller than normal text (18 px). What does
## not fit is cut after its first sentence, never in the middle and never with a sentence lost; in English
## nothing is cut. The cut ones are printed.

const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Qa = preload("res://scripts/qa.gd")
const NORMAL := 18
const COACH := [
	"Tap a tile beside the gap, or pull it in.",
	"A whole line moves too: tap a tile further off, in line with the gap.",
	"A brass pin means: this tile is home.",
]


func run() -> void:
	var g := await open_game(Vector2i(375, 667))
	Qa.show(g, "solved1")
	var cut := {}
	for pair in I18n.offered():
		var lang: String = pair[0]
		g.set_language(lang)
		g.relocalize()
		if lang != "en" and TranslationServer.get_locale() == "en":
			continue  # no font on this machine
		await settle(2)
		var sentences := _sentences(g)
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(g)
			await settle(2)
			for whole in sentences:
				_check_line(g, lang, large, whole, cut)
	Display.set_large_text(false)
	print("  cut after the first sentence, by language: %s" % cut)
	expect(not cut.has("en"), "nothing is cut in English")
	g.set_language("")
	await close_game(g)


## The sentences of the line, in the current language.
func _sentences(g: Node) -> Array:
	var out: Array = []
	for text in COACH:
		out.append(I18n.t(text))
	var shortest := {"cells": range(9), "tiles": [], "pushes": range(24)}
	out.append(Words.hint(shortest, 2))
	out.append(Words.hint({"cells": [1, 2], "tiles": [12, 13], "pushes": range(24)}, 2))
	out.append(Words.hint({"cells": [1], "tiles": [12], "pushes": range(24)}, 2))
	out.append(I18n.t("Only tiles in line with the gap can move."))
	for kind in ["numbers", "picture", "both"]:
		out.append(Words.face(kind))
	out.append(Words.status(g))
	return out


func _plain(text: String) -> String:
	return text.replace("\u00a0", " ")


func _check_line(g: Node, lang: String, large: bool, whole: String, cut: Dictionary) -> void:
	g._say(whole)
	var shown := _plain(g.status_label.text)  # the label shows a no-break space where a space stands
	var tag := "%s%s" % [lang, " large" if large else ""]
	expect(shown == whole or shown == Words.first_sentence(whole), "%s: the line is the sentence or its first part: %s" % [tag, shown])
	expect(_plain(g.status_label.accessibility_name) == whole, "%s: a screen reader gets the whole line" % tag)
	if shown != whole:
		cut[lang] = int(cut.get(lang, 0)) + 1
		print("  cut %s: \"%s\" -> \"%s\"" % [tag, whole.left(60), shown])
	var rows: int = g.status_label.get_line_count()
	var px: int = g.status_label.get_theme_font_size("font_size")
	expect(rows <= 2 and px >= NORMAL, "%s: %d rows at %d px (at least %d): %s" % [tag, rows, px, NORMAL, whole.left(50)])
