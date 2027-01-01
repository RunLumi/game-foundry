extends RefCounted
## The "?" sheet: the rules in three small boards, the thoughts of the last hint, and every sign.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Glaze = preload("res://scripts/glaze.gd")
const Kiln = preload("res://scripts/kiln.gd")
const I18n = preload("res://scripts/i18n.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")

const SAMPLE := "aabbcdeecdffgghh|3+,1-,5+,4x,2/,12x,7+,2x|1234341221434321"
## [numbers on the small board, sentence]
const STEPS := [
	["cage", "The clue in the corner of a cage is what its numbers make: + sum, × product, − difference, ÷ quotient."],
	["rows", "Each row and each column has every number once: 1 to 4 on a 4 × 4 board, 1 to 7 on 7 × 7."],
	["done", "Tap a square, then a number. A cage that makes its clue is fired and shines. The same number may stand in a cage twice, if not in one row or column."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["clay", "Dry clay: this cage does not make its clue yet"],
	["glazed", "Glazed: this cage makes its clue"],
	["wrong", "This number cannot be right here"],
	["pencil", "Your notes: numbers that could go here"],
	["ring", "The hint means this square"],
	["undo", "Takes back the last change"],
	["notes", "Notes on or off: numbers go in small, as a reminder"],
	["erase", "Empties the chosen square"],
	["hint", "A hint with its reasons, one at a time. The last press fills in the number"],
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
		var r := Rect2(c - Vector2(24, 24), Vector2(48, 48))
		match kind:
			"clay", "glazed", "wrong", "pencil", "ring":
				draw_rect(r.grow(2), P.GROUT)
				draw_rect(r, P.GLAZES[0] if kind == "glazed" else P.CLAY[0])
				if kind == "glazed":
					Glaze.relief(self, c, 17.0, 0, Color(P.GROUT, 0.4))
					Glaze.gloss(self, r, 1.0)
				elif kind == "clay":
					Glaze.grain(self, r.grow(-3), 5)
				elif kind == "ring":
					draw_rect(r.grow(-2), P.EMBER, false, 4.0)
				elif kind == "pencil":
					for k in 3:
						draw_string(font, Vector2(r.position.x + 5 + 14 * k, r.end.y - 6), str([1, 3, 4][k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, P.MUTED)
				else:
					draw_string(font, c + Vector2(-8, 10), "3", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, P.WARN)
					draw_line(Vector2(r.position.x + 10, r.end.y - 5), Vector2(r.end.x - 10, r.end.y - 5), P.WARN, 3.0)
					for d in [Vector2(1, 1), Vector2(1, -1)]:
						draw_line(Vector2(r.end.x - 9, r.position.y + 9) - d * 4, Vector2(r.end.x - 9, r.position.y + 9) + d * 4, P.WARN, 3.0, true)
			_:
				if kind.begins_with("mark_"):
					Glaze.mark(self, kind.trim_prefix("mark_"), c, 30.0, 3)
				else:
					Glaze.sign(self, kind, c, 15.0, P.INK)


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
	var board := Boards.unpack(SAMPLE)
	var entries: Array = board["solution"].duplicate()
	for cell in entries.size():
		if what == "cage" and cell > 1 or what == "rows" and cell / 4 != 0 and cell % 4 != 0:
			entries[cell] = 0
	var art := Kiln.new()
	art.still = true
	art.small = true
	art.font = g.kiln.font
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.custom_minimum_size = Vector2(150, 150)
	art.solved = what == "done"
	art.open(board["level"], entries, Rules.blank(board["level"]))
	for square in art.squares:
		square.focus_mode = Control.FOCUS_NONE
		square.accessibility_name = " "
		square.visible = false
	return art
