extends RefCounted
## The "?" sheet: the rules in three small boards, the thoughts of the last hint, and every sign.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Amber = preload("res://scripts/amber.gd")
const Strings = preload("res://scripts/strings.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")

## [which small board, sentence]
const STEPS := [
	["swap", "Each row already holds all its numbers. Tap two beads of a row, or pull one along, and they swap."],
	["dots", "A white pearl joins numbers one apart, like 3 and 4. A black pearl joins a number and its double, like 2 and 4. No pearl: neither. 1 and 2 can have either pearl."],
	["done", "No number is twice in a column. A bead turns clear when everything around it is right. Clear them all."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["cloudy", "Cloudy: something around this bead is not right yet"],
	["clear", "Clear: everything around this bead is right"],
	["pearl", "White pearl: the two numbers are one apart"],
	["jet", "Black pearl: one number is double the other"],
	["gold", "Gold: this pearl is right"],
	["missing", "Broken ring: these two numbers would need a pearl, but there is none"],
	["clasp", "Silver ends: this bead is right and stays"],
	["tied", "A knot: you tied this bead to its place"],
	["ring", "The hint means this place"],
	["undo", "Takes back the last change"],
	["knot", "Ties the chosen bead to its place, or unties it"],
	["hint", "A hint with its reasons, one at a time. The last press puts the bead in its place"],
	["mark_done", "Board done"],
	["mark_here_open", "The board you are on"],
	["mark_begun", "Board begun"],
	["mark_open", "Open board"],
]


class Sign extends Control:
	var kind := ""
	var font: Font

	func _draw() -> void:
		var c := size * 0.5
		if kind.begins_with("mark_"):
			Amber.mark(self, kind.trim_prefix("mark_"), c, 34.0, 3)
			return
		if kind in ["undo", "knot", "hint"]:
			Amber.sign(self, kind, c, 15.0, P.INK)
			return
		var tray := StyleBoxFlat.new()
		tray.bg_color = P.TRAY
		tray.set_corner_radius_all(14)
		draw_style_box(tray, Rect2(c - Vector2(28, 28), Vector2(56, 56)))
		match kind:
			"pearl", "jet":
				Amber.dot(self, "w" if kind == "pearl" else "b", c, 11.0)
			"gold":
				draw_line(c - Vector2(26, 0), c + Vector2(26, 0), P.GOLD, 5.0)
				draw_circle(c, 13.5, P.GOLD, true, -1.0, true)
				Amber.dot(self, "w", c, 11.0)
			"missing":
				Amber.missing(self, c, 10.0)
			_:
				Amber.bead(self, c, 21.0, 1.0 if kind == "clear" else 0.0, 1)
				if kind == "clasp":
					Amber.clasp(self, c, 21.0)
				elif kind == "tied":
					Amber.knot(self, c + Vector2(14, -14), 9.0)
				elif kind == "ring":
					var ring := Keys.box(P.CLEAR, P.RING, 3, 16)
					draw_style_box(ring, Rect2(c - Vector2(24, 24), Vector2(48, 48)))


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0], g), I18n.t(step[1]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.font = g.f_ui_bold
		art.custom_minimum_size = Vector2(64, 60)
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


## A small board drawn by the game's own code; it cannot be pressed.
static func _picture(what: String, g: Control) -> Control:
	var level := Boards.make(0)
	var entries := Boards.solution(0).duplicate()
	if what != "done":
		entries = level["start"].duplicate()
	var art := Strings.new()
	art.still = true
	art.small = true
	art.font = g.board.font
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.custom_minimum_size = Vector2(132, 132)
	art.solved = what == "done"
	var knots: Array = []
	knots.resize(entries.size())
	knots.fill(0)
	if what == "dots":  # the two upper strings are right
		for cell in 8:
			entries[cell] = Boards.solution(0)[cell]
	art.open(level, entries, knots)
	if what == "swap":
		for cell in entries.size():
			if not level["tied"].has(cell) and entries[cell] != Boards.solution(0)[cell]:
				art.selected = cell
				break
	for place in art.places:
		place.focus_mode = Control.FOCUS_NONE
		place.accessibility_name = " "
		place.visible = false
	return art
