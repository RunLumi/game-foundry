extends RefCounted
## The "?" sheet: the rules in three small boards, the reason of the last hint, and every sign.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Signs = preload("res://scripts/signs.gd")
const BoardView = preload("res://scripts/board_view.gd")
const I18n = preload("res://scripts/i18n.gd")
const Pictures = preload("res://scripts/pictures.gd")

## [which small board, sentence]
const STEPS := [
	["tap", "Tap a tile beside the gap, or pull it, and it slides in."],
	["line", "A whole line can move: tap the tile at its far end, in line with the gap."],
	["done", "Bring every tile to its place. The small plan at the top shows the finished board; tap it to see it large."],
]
## Every sign the page can show, with its meaning.
const SIGNS := [
	["pin", "Brass pin: this tile is home"],
	["closed", "Closed groove: two neighbors are home"],
	["ring", "White ring: the tile the hint means"],
	["corners", "Brass corners: where it belongs"],
	["arrow", "Arrow: the push to make"],
	["undo", "Takes back the last push"],
	["face", "Numbers, a picture, or both"],
	["hint", "Shows the next tile and its place. Each further press makes one push"],
	["boards", "All boards, and the board of the day"],
	["done", "Board done"],
	["begun", "Board begun"],
	["open", "Open board"],
]


class Sign extends Control:
	var kind := ""

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"pin":
				_wood(Rect2(c - Vector2(24, 24), Vector2(48, 48)))
				draw_circle(c + Vector2(0, 14), 6.0, P.BRASS_DARK, true, -1.0, true)
				draw_circle(c + Vector2(0, 14), 4.5, P.BRASS, true, -1.0, true)
			"closed":
				_wood(Rect2(c - Vector2(30, 15), Vector2(60, 30)))
				draw_line(c - Vector2(0, 15), c + Vector2(0, 15), Color(P.TILE_INK, 0.35), 1.0)
			"ring":
				_wood(Rect2(c - Vector2(22, 22), Vector2(44, 44)))
				draw_style_box(Keys.box(P.CLEAR, P.RING_EDGE, 7, 11), Rect2(c - Vector2(25, 25), Vector2(50, 50)))
				draw_style_box(Keys.box(P.CLEAR, P.RING, 4, 10), Rect2(c - Vector2(24, 24), Vector2(48, 48)))
			"corners":
				draw_style_box(Keys.box(P.WELL, P.CLEAR, 0, 6), Rect2(c - Vector2(27, 27), Vector2(54, 54)))
				for x in [-1.0, 1.0]:
					for y in [-1.0, 1.0]:
						var at := c + Vector2(x, y) * 21.0
						draw_polyline(PackedVector2Array([at - Vector2(x * 13.0, 0), at, at - Vector2(0, y * 13.0)]), P.BRASS, 4.0, true)
			"arrow":
				draw_style_box(Keys.box(P.WELL, P.CLEAR, 0, 6), Rect2(c - Vector2(27, 27), Vector2(54, 54)))
				draw_line(c - Vector2(17, 0), c + Vector2(17, 0), P.RING, 4.5, true)
				draw_polyline(PackedVector2Array([c + Vector2(7, -10), c + Vector2(17, 0), c + Vector2(7, 10)]), P.RING, 4.5, true)
			_:
				draw_style_box(Keys.box(P.KEY if kind in ["undo", "face", "hint", "boards"] else P.SHEET), Rect2(c - Vector2(27, 25), Vector2(54, 50)))
				var ink := P.ON_BENCH if kind in ["undo", "face", "hint", "boards"] else P.ACCENT
				Signs.draw(self, "both" if kind == "face" else kind, c, 13.0, ink)

	func _wood(rect: Rect2) -> void:
		var plank := Pictures.plank(0)
		if plank != null:
			draw_texture_rect_region(plank, rect, Rect2(Vector2(100, 100), rect.size * 4.0))
		else:
			draw_rect(rect, P.MAPLE)
		draw_rect(rect, P.WALNUT, false, 1.5)


static func fill(body: VBoxContainer, g: Control) -> void:
	for step in STEPS:
		_row(body, g, _picture(step[0], g), I18n.t(step[1]))
	Keys.label(body, I18n.t("Why?"), g.f_ui_bold, 17, P.MUTED)
	var why: String = g.why_text()
	var line := Keys.label(body, why if why != "" else I18n.t("Press the light bulb first. Then the reason is here."), g.f_ui, 17)
	line.name = "WhyLabel"
	Keys.label(body, I18n.t("On the page"), g.f_ui_bold, 17, P.MUTED)
	for entry in SIGNS:
		var art := Sign.new()
		art.kind = entry[0]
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
	var goal := [1, 2, 3, 4, 5, 6, 7, 8, 0]
	var shown: Dictionary = {"tap": [[1, 2, 3, 4, 5, 6, 7, 0, 8], 8], "line": [[1, 2, 3, 4, 5, 6, 0, 7, 8], 8], "done": [goal, -1]}
	var art := BoardView.new()
	art.small = true
	art.still = true
	art.font = g.board.font
	art.plank = Pictures.plank(0)
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	art.custom_minimum_size = Vector2(128, 128)
	art.open(3, shown[what][0], goal)
	art.hint_push = shown[what][1]
	return art
