extends RefCounted
## What the page says: names, counts, the coach on the first board, hints, the end of a board.

const I18n = preload("res://scripts/i18n.gd")
const Trays = preload("res://scripts/trays.gd")
const Rules = preload("res://scripts/rules.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")


static func book_name(book: int) -> String:
	return I18n.t(Trays.NAMES[book])


static func size_name(n: int) -> String:
	return "%d × %d" % [n, n]


## How the finished board runs, "" for the usual order.
static func order_name(kind: String) -> String:
	match kind:
		"columns":
			return I18n.t("Columns")
		"backwards":
			return I18n.t("Backwards")
		"snake":
			return I18n.t("Snake")
		"snail":
			return I18n.t("Snail")
	return ""


## The name of the open board, and shorter ones for narrow pages and long languages.
static func round_names(g: Control) -> Array:
	var order := order_name(g.tray["kind"])
	var size := size_name(g.tray["n"])
	if g.in_daily():
		var date: String = g.state["day"]["date"]
		var today := I18n.t("Today's board") if date == Daily.today() else date  # played past midnight
		return [today if order == "" else "%s · %s" % [today, order], today, size]
	var number := Trays.number_of(g.index())
	var board := I18n.t("Board %d") % number
	if order == "":
		return ["%s · %s" % [book_name(g.tray["book"]), board], "%s · %d" % [book_name(g.tray["book"]), number], "%s · %d" % [size, number]]
	return ["%s · %s" % [order, board], "%s · %d" % [order, number], "%s · %d" % [size, number]]


static func count(part: Dictionary, tray: Dictionary) -> String:
	return "%s   %s" % [I18n.t("Home: %d of %d") % [Rules.home(part["entries"], tray["goal"]), tray["n"] * tray["n"] - 1],
		I18n.t("Slides: %d") % int(part["moves"])]


static func face(kind: String) -> String:
	match kind:
		"picture":
			return I18n.t("The tiles show a picture.")
		"both":
			return I18n.t("The tiles show a picture and their numbers.")
	return I18n.t("The tiles show numbers.")


static func status(g: Control) -> String:
	if g.is_solved():
		return _solved(g)
	if g._message != "":
		return g._message
	if not g._route.is_empty():
		return hint(g._route, g._step)
	return _coach(g)


## On board 1 the page teaches while the hands play.
static func _coach(g: Control) -> String:
	if g.in_daily() or g.index() != 0 or g.state["done"].has("0"):
		return ""
	match mini(g.part["back"].size(), 3):
		0:
			return I18n.t("Tap a tile beside the gap, or pull it in.")
		1:
			return I18n.t("A whole line moves too: tap a tile further off, in line with the gap.")
		2:
			return I18n.t("A brass pin means: this tile is home.")
	return ""


static func hint(route: Dictionary, step: int) -> String:
	var left: int = route["pushes"].size() - step
	if route["cells"].size() >= 9:
		return I18n.t("This is the shortest way from here. Pushes left: %d") % left
	var tiles: Array = route["tiles"]
	if tiles.size() == 2:
		return I18n.t("%d and %d go in together. Pushes left: %d") % [tiles[0], tiles[1], left]
	return I18n.t("Bring %d to the brass corners. Pushes left: %d") % [tiles[0], left]


static func why(route: Dictionary, n: int) -> String:
	if n == 3:
		return I18n.t("Eight tiles are few enough to try every way. This one is the shortest.")
	if route["cells"].size() >= 9:
		return I18n.t("Everything around the last nine places is done, so only these tiles still move.")
	if route["tiles"].size() == 2:
		return I18n.t("The last two tiles of a line go in together. Alone, the second would push the first out again.")
	return I18n.t("Finish the top row, then the left column, then the next row. What is done is not touched again.")


static func _solved(g: Control) -> String:
	var out: Array = [Daily.status_text(g.state["day"]["date"]) if g.in_daily() else I18n.t("In order.")]
	if g._note != "":
		out.append(g._note)
	if not g.in_daily():
		var best := int(g.state["best"].get(str(g.index()), 0))
		if best > 0:
			out.append(I18n.t("Your best: %d.") % best)
		if int(g.tray["minimum"]) > 0:
			out.append(I18n.t("Shortest way: %d.") % int(g.tray["minimum"]))
	var hints := HintLog.solved_note(g.level_key())
	if hints != "":
		out.append(hints)
	return " ".join(PackedStringArray(out))


## Everything up to the first full stop, in any script.
static func first_sentence(text: String) -> String:
	for i in text.length():
		if text[i] in ["。", "।", "။", "።", "។", "۔"] or (text[i] in [".", "!", "?", "։"] and (i + 1 >= text.length() or text[i + 1] in [" ", "\n"])):
			return text.substr(0, i + 1)
	return text


## "Row 2, column 3, 12, can slide, home"
static func name_places(g: Control) -> void:
	var n: int = g.tray["n"]
	var entries: Array = g.part["entries"]
	for cell in g.board.places.size():
		var value := int(entries[cell])
		var words: Array = [I18n.t("Row %d, column %d") % [cell / n + 1, cell % n + 1]]
		if value == 0:
			words.append(I18n.t("gap"))
		else:
			words.append(str(value))
			if value == int(g.tray["goal"][cell]):
				words.append(I18n.t("home"))
			if not Rules.line(n, entries, cell).is_empty() and not g.is_solved():
				words.append(I18n.t("can slide"))
			if cell == g.board.hint_push:
				words.append(I18n.t("hint: push this one"))
		g.board.places[cell].accessibility_name = ", ".join(PackedStringArray(words))


## The badges so far and the next one.
static func badges(state: Dictionary) -> Array:
	var earned := Milestones.badges_text(Trays.COUNT)
	if int(state["earned"]) >= Trays.LENGTH[0]:  # every board of 1.0
		earned += ", %s (%d)" % [I18n.t("Every Board"), Trays.LENGTH[0]]
	return [earned, Milestones.next_text(Trays.COUNT)]
