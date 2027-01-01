extends RefCounted
## The "?" sheet: three small canvases, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Signs = preload("res://scripts/signs.gd")
const Easel = preload("res://scripts/easel.gd")
const Rules = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")

## A five by five heart, and how much of it is painted in each step.
const HEART := "cream .R.R./RRRRR/RRRRR/.RRR./..R.."
const STEPS := [
	["one", "A number says how many squares side by side to paint."],
	["two", "Two numbers are two stretches, with at least one empty square between them."],
	["all", "When all numbers are right, the picture gets its colors."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["dab", "Painted"],
	["cross", "Your note: this square stays empty"],
	["dot", "Stays empty: all numbers of the line are painted"],
	["ticked", "This number is done"],
	["ghost", "The hint means this square"],
	["wrong", "This square is not right"],
	["brush", "Paints squares. On a painted square it takes the paint away"],
	["note", "Notes squares that stay empty"],
	["closer", "Shows the squares larger. Pull the small picture to look at another part"],
	["undo", "Takes back the last change"],
	["restart", "Starts the board again. Undo brings it back"],
	["hint", "A hint and its reason. Press twice and it makes the step"],
	["mark_done", "Board done"],
	["mark_begun", "Board begun"],
	["mark_open", "Open board"],
]


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		var box := Rect2(c - Vector2(19, 19), Vector2(38, 38))
		if kind in ["dab", "cross", "dot", "ghost", "wrong"]:
			draw_rect(box, P.CANVAS)
			draw_rect(box, P.RULE, false, 1.0)
		match kind:
			"dab":
				Signs.dab(self, box, 1)
			"cross", "dot":
				Signs.note(self, c, 38.0, kind == "dot")
			"ghost":
				draw_rect(box.grow(-6), Color(P.POINT, 0.28))
				draw_rect(box.grow(-6), P.POINT, false, 2.0)
			"wrong":
				Signs.dab(self, box, 2)
				draw_arc(c, 16.0, 0.0, TAU, 32, P.CANVAS, 7.0, true)
				draw_arc(c, 16.0, 0.0, TAU, 32, P.WARN, 3.5, true)
			"ticked":
				draw_string(Easel.Look.numbers(), c + Vector2(-6, 8), "3", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.TICKED)
				draw_line(c + Vector2(-6, 12), c + Vector2(6, 12), P.TICKED, 2.0)
			"mark_done", "mark_begun", "mark_open":
				Signs.mark(self, kind.trim_prefix("mark_"), c, 13.0)
			_:
				Signs.sign(self, kind, c, 15.0, P.INK)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0]), I18n.t(step[1]))
	Keys.label(body, I18n.t("Draw with your finger to paint several squares at once."), g.f_ui, 17)
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.custom_minimum_size = Vector2(64, 50)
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


## The heart on the game's own canvas; it cannot be pressed.
static func _picture(what: String) -> Control:
	var board := Boards.parse(HEART)
	var marks := Rules.blank(board)
	for row in {"one": [1], "two": [0, 1], "all": [0, 1, 2, 3, 4]}[what]:
		for c in range(row * 5, row * 5 + 5):
			marks[c] = board["answer"][c]
	var art := Easel.new()
	art.plain = true
	art.still = true
	art.custom_minimum_size = Vector2(136, 136)
	art.size = art.custom_minimum_size
	art.open(board, marks, what == "all")
	for cell in art.cells:
		cell.focus_mode = Control.FOCUS_NONE
		cell.accessibility_name = " "
		cell.visible = false
	return art
