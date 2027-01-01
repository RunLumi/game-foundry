extends "res://tests/base.gd"
## Every sentence the lines under the board can say, in every language, takes two rows at most on
## the narrowest phone, in normal and Larger text, and never gets smaller than normal text. What does
## not fit is cut after its first sentence, never in the middle; in English nothing is cut.
const I18n = preload("res://scripts/i18n.gd")
const NORMAL := 17


func _sentences() -> Array:
	var out: Array = []
	for key in Hints.REASONS:
		var text: String = I18n.t(Hints.REASONS[key])
		if text.contains("%d"):
			text = text % 5
		elif text.contains("%s"):
			text = text % "2, 4, 5"
		out.append(text if key in ["mistake", "basic"] else "4/5 · " + text)
	for text in [Hints.LONG, "Tap a bead first.", "Tap a bead.", "This bead has silver ends. It is right and stays.", "Now tap another bead of the same row. The two swap.",
			"A white pearl joins numbers one apart. A black pearl joins a number and its double.", "No pearl: neither. And no number is twice in a column.",
			"A bead turns clear when everything around it is right."]:
		out.append(I18n.t(text))
	for text in ["%d and %d are not one apart, as the white pearl wants.", "%d and %d: neither is double the other, as the black pearl wants.", "%d and %d would need a pearl between them."]:
		out.append(I18n.t(text) % [6, 7])
	out.append(I18n.t("The number %d is twice in this column.") % 5)
	out.append(I18n.t("Every bead is clear.") + "\n" + I18n.t("Swaps: %d. Shortest way: %d.") % [24, 18])
	return out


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
			for whole in _sentences():
				g._say(whole)
				var shown: String = g.status_label.text
				expect(whole.contains(shown) and g.status_label.accessibility_name == whole, "%s: the line is the sentence or its first part" % lang)
				if shown != whole:
					cut[lang] = int(cut.get(lang, 0)) + 1
				var rows: int = g.status_label.get_line_count()
				var px: int = g.status_label.get_theme_font_size("font_size")
				expect(rows <= 2 and px >= NORMAL, "%s%s: %d rows at %d px: %s" % [lang, " large" if large else "", rows, px, whole])
	# the last resort: a very long hint loses its count, never its words
	g.set_language("en")
	g.relocalize()
	await settle(3)
	var long := "word ".repeat(30).strip_edges()
	for steps in [1, 3]:
		g._thoughts = range(steps)
		g._thought = 0
		g._say(long if steps == 1 else "1/3 · " + long)
		expect(say(g) == long, "a long hint of %d thoughts keeps its words: %s" % [steps, say(g)])
	g._forget_hint()
	print("  cut after the first sentence, by language: %s" % cut)
	expect(not cut.has("en"), "nothing is cut in English")
	Display.set_large_text(false)
	g.set_language("")
	await close_game(g)
