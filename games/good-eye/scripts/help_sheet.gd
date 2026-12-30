extends RefCounted
## The "?" sheet: three drawn steps, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Strip = preload("res://scripts/strip.gd")
const ShapeBoard = preload("res://scripts/shape_board.gd")
const I18n = preload("res://scripts/i18n.gd")

const STEPS := [
	["draw", "Draw a line across the paper with your finger."],
	["adjust", "Adjust it: tap to slide the line, pull a handle to turn it."],
	["cut", "Press Cut. The numbers show how much of the paper each piece has."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["slice", "Coloured slice: what was missing. The line behind it is the exact half."],
	["turn_left", "Turns the line by one step"],
	["move", "Moves the line by one step, the way the arrow points"],
	["undo", "Takes back the last change of the line"],
	["hint", "A hint. Press twice and it makes one step for you"],
	["lit", "Ring with a pointer: the hint means these keys"],
	["mark_passed", "Board done"],
	["mark_current", "The board you are on"],
	["mark_open", "Open board"],
	["mark_locked", "Closed: finish the board before it"],
]
const ART := Vector2(72, 60)


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		if kind.begins_with("mark_"):
			Strip.paint_mark(self, kind.trim_prefix("mark_"), c, 10.0, P.PAPERS[0])
		elif kind == "lit":
			Icons.paint(self, "turn_right", c + Vector2(0, 5), 12.0, P.INK)
			draw_arc(c + Vector2(0, 5), 23.0, 0.0, TAU, 40, P.INK, 3.0, true)
			var top := c + Vector2(0, -20)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-7, -8), top + Vector2(7, -8), top]), P.INK)
		else:
			Icons.paint(self, kind, c, 15.0, P.INK)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0], g.f_ui_bold), I18n.t(step[1]))
	Keys.label(body, I18n.t("Boards open one after another. Each one asks for a certain closeness to half."), g.f_ui, 17)
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art: Control = _picture("slice", null) if entry[0] == "slice" else _sign(entry[0])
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


static func _sign(kind: String) -> Sign:
	var sign := Sign.new()
	sign.kind = kind
	sign.custom_minimum_size = ART
	return sign


## A small page drawn by the game's own board.
static func _picture(kind: String, numbers: Font) -> Control:
	var page := ShapeBoard.new()
	page.custom_minimum_size = Vector2(104, 84)
	page.clip_contents = true
	page.layout_direction = Control.LAYOUT_DIRECTION_LTR
	page.set_round(PackedVector2Array([Vector2(-0.34, -0.36), Vector2(0.30, -0.44), Vector2(0.46, 0.16), Vector2(0.02, 0.44), Vector2(-0.44, 0.22)]))
	page.colors = P.PAPERS[0]
	if kind == "draw":
		page.coach_still = true
		page.coach = true
	page.set_line(-24.0, 0.0 if kind != "cut" and kind != "slice" else 0.09)
	if kind == "cut" or kind == "slice":
		page.revealed = true
		page.show_half = kind == "slice"
		if kind == "cut":
			page.custom_minimum_size = Vector2(124, 124)
			page.number_font = numbers
			page.number_px = 16
	return page
