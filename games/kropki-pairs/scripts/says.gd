extends RefCounted
## Longer words of the page: what is wrong around the chosen bead, what a screen reader hears, where
## a text may be cut.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DOTS := {"w": "white pearl", "b": "black pearl"}


## The first thing that is not right around the chosen bead; "" when all is well or none is chosen.
## It names only what anybody can check on the board, never what would be right.
static func fault(g: Control, cell: int) -> String:
	if cell < 0:
		return ""
	var entries: Array = g.state["entries"]
	for pair in g.level["around"][cell]:
		var a := int(entries[cell])
		var b := int(entries[pair[0]])
		if Rules.fits(pair[1], a, b):
			continue
		match pair[1]:
			"w":
				return I18n.t("%d and %d are not one apart, as the white pearl wants.") % [a, b]
			"b":
				return I18n.t("%d and %d: neither is double the other, as the black pearl wants.") % [a, b]
		if a != b:
			return I18n.t("%d and %d would need a pearl between them.") % [a, b]
	if not Rules.twins(g.level, entries, cell).is_empty():
		return I18n.t("The number %d is twice in this column.") % int(entries[cell])
	return ""


## What a screen reader says for each bead: place, number, dots around it, and how it is.
static func name_places(g: Control) -> void:
	var n: int = g.level["size"]
	for i in g.board.places.size():
		var words := PackedStringArray([I18n.t("Row %d, column %d: %d") % [i / n + 1, i % n + 1, int(g.state["entries"][i])]])
		for pair in g.level["around"][i]:
			if pair[1] != ".":
				var way: String = {1: "right", -1: "left"}.get(pair[0] - i, "below" if pair[0] > i else "above")
				words.append("%s: %s" % [I18n.t(way), I18n.t(DOTS[pair[1]])])
		if g.level["tied"].has(i):
			words.append(I18n.t("Silver ends: this bead is right and stays"))
		elif int(g.state["knots"][i]) > 0:
			words.append(I18n.t("A knot: you tied this bead to its place"))
		if g.board.is_lit(i):
			words.append(I18n.t("Clear: everything around this bead is right"))
		else:
			words.append(fault(g, i).trim_suffix("."))
		if g.board.hint_cells.has(i):
			words.append(I18n.t("The hint means this place"))
		elif g.board.hint_area.has(i):
			words.append(I18n.t("Hint"))
		g.board.places[i].accessibility_name = ". ".join(words)
		g.board.places[i].set_pressed_no_signal(i == g.board.selected)


## Badges earned, also those of version 1.0, whose boards counted twice and more; then the next one.
static func badges(state: Dictionary, total: int) -> Array:
	var done: int = state["done"].size()
	var best := maxi(done, int(state["earned"]))
	var names := PackedStringArray()
	for step in Milestones.STEPS:
		if best >= step:
			names.append(I18n.t(Milestones.NAMES[step]))
			continue
		var next: String = "%d more board to the %s badge." if step - done == 1 else "%d more boards to the %s badge."
		return [I18n.t("Badges: %s") % ", ".join(names) if names.size() > 0 else "", I18n.t(next) % [step - done, I18n.t(Milestones.NAMES[step])]]
	return [Milestones.badges_text(total), Milestones.next_text(total)]


static func first_sentence(text: String) -> String:
	for i in text.length() - 1:
		if text[i] in "。।။។" or (text[i] in ".!۔།։" and text[i + 1] in " \n"):
			return text.substr(0, i + 1)
	return text
