extends RefCounted
## The "?" sheet: three small boards, the reason for the last hint, and every sign of the page.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Icons = preload("res://scripts/icons.gd")
const Street = preload("res://scripts/street.gd")
const Lane = preload("res://scripts/lane.gd")
const I18n = preload("res://scripts/i18n.gd")

## [walls, entries of a 3x3 board, sentence]
const STEPS := [
	[[[2, -1], [6, -1]], [0, 0, 3, 0, 1, 0, 3, 0, 0], "Hang lamps. Light runs across and down until a house stops it."],
	[[[0, -1], [8, -1]], [3, 0, 0, 1, 0, 1, 0, 0, 3], "Lamps must not shine on each other."],
	[[[1, 0], [4, 2], [6, -1]], [0, 3, 0, 1, 3, 1, 3, 0, 0], "A number says how many lamps stand right beside that house. Its windows light up when it has them all."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["house_none", "House without a number: any number of lamps"],
	["house_short", "It still needs lamps"],
	["house_met", "It has all its lamps"],
	["house_over", "Too many lamps beside it"],
	["clash", "These two lamps shine on each other"],
	["cross", "Your note: no lamp here. Tap a lamp to turn it into a cross"],
	["ring", "The hint means this square"],
	["undo", "Takes back the last change"],
	["restart", "Starts the board again. Undo brings it back"],
	["hint", "A hint and its reason. Press twice and it makes the step"],
	["mark_done", "Board done"],
	["mark_here", "The board you are on"],
	["mark_open", "Open board"],
	["mark_closed", "Closed: finish the board before it"],
]


class Sign extends Control:
	var kind := ""
	var font: Font

	func _draw() -> void:
		var c := size * 0.5
		var u := 44.0
		var box := Rect2(c - Vector2.ONE * u * 0.5, Vector2.ONE * u)
		if kind.begins_with("mark_"):
			Street.paint_mark(self, kind.trim_prefix("mark_"), c + Vector2(0, 6), 28.0)
		elif kind.begins_with("house_"):
			var state := kind.trim_prefix("house_")
			Icons.house(self, box, -1 if state == "none" else 2, state, false, font)
		elif kind == "clash":
			Icons.lantern(self, Vector2(12, c.y), 40.0)
			Icons.lantern(self, Vector2(size.x - 12, c.y), 40.0)
			Icons.clash(self, Vector2(8, c.y), Vector2(size.x - 8, c.y), 40.0)
		elif kind == "cross" or kind == "ring":
			var tile := StyleBoxFlat.new()
			tile.set_corner_radius_all(6)
			tile.bg_color = P.HOURS[0]["square"]
			if kind == "ring":
				tile.border_color = P.CREAM
				tile.set_border_width_all(4)
			draw_style_box(tile, box)
			if kind == "cross":
				Icons.cross(self, c, u, P.CREAM)
		else:
			Icons.sign(self, kind, c, 15.0, P.CREAM)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0], step[1], g.lane.font), I18n.t(step[2]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui_bold, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
		art.font = g.lane.font
		art.custom_minimum_size = Vector2(72, 56)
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


## A small board drawn by the game's own lane; it cannot be pressed.
static func _picture(walls: Array, entries: Array, font: Font) -> Control:
	var small := Lane.new()
	small.still = true
	small.font = font
	small.small = true
	small.clip_contents = true
	small.custom_minimum_size = Vector2(102, 102)
	small.open({"size": 3, "walls": walls}, entries)
	small.custom_minimum_size.y = 102
	for cell in small.cells:
		cell.focus_mode = Control.FOCUS_NONE
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.accessibility_name = " "
		cell.visible = false
	return small
