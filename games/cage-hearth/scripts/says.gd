extends RefCounted
## Longer words of the page: the sets of a cage, what a screen reader hears, where a text may be cut.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const Hints = preload("res://scripts/hints.gd")
const MOST_SETS := 8


## The sets of numbers that can fill the chosen cage: "12×   2·6   3·4".
static func sets(g: Control) -> String:
	if not g.show_sets or g.kiln.selected < 0:
		return ""
	var cage: Dictionary = g._chosen_cage()
	if cage["cells"].size() == 1:
		return ""
	var found := Logic.sets(cage, int(g.level["size"]))
	var words := PackedStringArray()
	for one in found.slice(0, MOST_SETS if found.size() > MOST_SETS + 1 else found.size()):
		words.append("·".join(one.map(func(d: int) -> String: return str(d))))
	if found.size() > words.size():
		words.append("+%d" % (found.size() - words.size()))
	return I18n.clue("%s:  %s" % [Rules.label(cage), "   ".join(words)])


## What a screen reader says for each square: place, number or notes, cage.
static func name_squares(g: Control) -> void:
	var n: int = g.level["size"]
	for i in g.kiln.squares.size():
		var value := int(g.state["entries"][i])
		var inside := str(value) if value > 0 else I18n.t("empty")
		if value == 0 and int(g.state["notes"][i]) > 0:
			inside = "%s: %s" % [I18n.t("Notes"), Hints.list(int(g.state["notes"][i]))]
		var cage: Dictionary = g.level["cages"][g.kiln.cage_at(i)]
		g.kiln.squares[i].accessibility_name = I18n.t("Row %d, column %d: %s. Cage %s, squares: %d") % [i / n + 1, i % n + 1, inside, I18n.clue(Rules.label(cage)), cage["cells"].size()]
		if g.kiln.is_fired(g.kiln.cage_at(i)):
			g.kiln.squares[i].accessibility_name += ". " + I18n.t("Glazed: this cage makes its clue")
		if g.kiln.hint_cells.has(i):
			g.kiln.squares[i].accessibility_name += ". " + I18n.t("The hint means this square")
		elif g.kiln.hint_area.has(i):
			g.kiln.squares[i].accessibility_name += ". " + I18n.t("Hint")
		if g.kiln.is_faulty(i):
			g.kiln.squares[i].accessibility_name += ". " + I18n.t("This number cannot be right here")


static func first_sentence(text: String) -> String:
	for i in text.length() - 1:
		if text[i] in "。।။។" or (text[i] in ".!۔།։" and text[i + 1] == " "):
			return text.substr(0, i + 1)
	return text
