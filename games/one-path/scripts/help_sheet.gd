extends RefCounted
## The "?" sheet: three small signs, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Trail = preload("res://scripts/trail.gd")
const Tubes = preload("res://scripts/tubes.gd")
const Plate = preload("res://scripts/plate.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")

## [board, dots of its path that are met, sentence]
const STEPS := [
	["draw", "Light every line in one go. You may pass a dot again, but not a line that is lit."],
	["odd", "Count the lines at a dot. An odd number means: start here, or end here."],
	["twists", "An arrow goes one way only. A double line is lit twice."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["here", "You are here"],
	["start", "Where you began"],
	["lit", "A line that is lit"],
	["dark", "A line still dark"],
	["one_way", "Goes one way only"],
	["twice", "Is lit twice"],
	["ring", "The hint means this dot"],
	["wait", "This line has to wait"],
	["undo", "Takes back the last change"],
	["restart", "Starts the board again. Undo brings it back"],
	["hint", "A hint and its reason. Press twice and it makes the step"],
	["mark_done", "Board done"],
	["mark_here_open", "The board you are on"],
	["mark_begun", "Board begun"],
	["mark_open", "Open board"],
]


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		var tube := PackedVector2Array([Vector2(6, c.y), Vector2(size.x - 6, c.y)])
		match kind:
			"here", "start", "ring":
				draw_circle(c, 9.0, P.CREAM if kind == "ring" else P.GOLD, true, -1.0, true)
				if kind == "ring":
					draw_circle(c, 4.0, P.INK, true, -1.0, true)
				if kind == "start":
					draw_rect(Rect2(c - Vector2(16, 16), Vector2(32, 32)), P.CREAM, false, 2.5)
				else:
					draw_arc(c, 20.0 if kind == "ring" else 15.0, 0.0, TAU, 40, P.CREAM if kind == "ring" else P.GOLD, 3.5, true)
			"lit":
				Tubes.glow(self, tube, 6.0, P.GOLD, 1.0)
				Tubes.lit(self, tube, 6.0, P.GOLD)
			"dark", "one_way", "wait":
				Tubes.dark(self, tube, 6.0)
				if kind == "one_way":
					Tubes.arrows(self, tube, 6.0, P.CREAM)
				elif kind == "wait":
					Icons.cross(self, c, 44.0, P.WARN, 0.24)
			"twice":
				for by in [-7.0, 7.0]:
					Tubes.dark(self, Tubes.beside(tube, by), 5.0)
			_:
				if kind.begins_with("mark_"):
					Trail.paint_mark(self, kind.trim_prefix("mark_"), c, 28.0)
				else:
					Icons.sign(self, kind, c, 15.0, P.CREAM)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0]), I18n.t(step[1]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.custom_minimum_size = Vector2(80, 54)
		var row := _row(body, g, art, I18n.t(entry[1]))
		row.add_to_group("help_key")
		row.set_meta("kind", entry[0])


static func _row(body: VBoxContainer, g: Control, art: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	body.add_child(row)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	Keys.label(row, text, g.f_ui, 17).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


## The board each picture is drawn from, a real one of the game.
static func picture_board(what: String) -> int:
	match what:
		"draw":
			return Boards.START
		"odd":
			return Boards.START + 9  # the house
	# The simplest board with plain, one-way and double lines.
	var best := Boards.first_of(4)
	var least := 99
	for index in range(Boards.first_of(4), Boards.first_of(4) + Boards.size_of(4)):
		var edges: Array = Boards.make(index)["edges"]
		var kinds := {}
		for edge in edges:
			kinds[edge[2]] = true
		if kinds.size() == 3 and edges.size() < least:
			least = edges.size()
			best = index
	return best


## A small sign drawn by the game's own wall; it cannot be pressed.
static func _picture(what: String) -> Control:
	var level := Boards.make(picture_board(what))
	var art := Plate.new()
	art.still = true
	art.small = true
	art.custom_minimum_size = Vector2(118, 118)
	art.size = art.custom_minimum_size
	art.open(level, level["path"].slice(0, 5) if what == "draw" else [], P.GOLD)
	if what == "odd":
		art.hint_cells = [level["path"][0], level["path"][-1]]
	for cell in art.cells:
		cell.focus_mode = Control.FOCUS_NONE
		cell.accessibility_name = " "
		cell.visible = false
	return art
