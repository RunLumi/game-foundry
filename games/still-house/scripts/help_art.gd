extends Control
## The small drawings in the "?" sheet, made of the same floor, walls, screens and wind as the boards.

const Art = preload("res://scripts/art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font


## A row of `n` squares from `o`, `s` wide, with walls after the squares in `walls` and all round.
func _floor(o: Vector2, s: float, n: int, walls: Array, rows: int = 1) -> void:
	var r := Rect2(o, Vector2(s * n, s * rows))
	Art.boards(self, r, pal["floor"], true, s / 3.0)
	for k in range(1, n):
		var wall := k in walls
		draw_line(o + Vector2(k * s, 0), o + Vector2(k * s, s * rows), pal["wall"] if wall else Color(pal["wall"], 0.22), 3.0 if wall else 1.0)
	for k in range(1, rows):
		draw_line(o + Vector2(0, k * s), o + Vector2(s * n, k * s), Color(pal["wall"], 0.22), 1.0)
	draw_rect(r, pal["wall"], false, 3.0)


func _sq(o: Vector2, s: float, x: int, y: int = 0) -> Rect2:
	return Rect2(o + Vector2(x, y) * s, Vector2(s, s))


func _number(c: Vector2, text: String, ink: Color) -> void:
	if font == null:
		return
	var dims := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	draw_string(font, c + Vector2(-dims.x / 2.0, font.get_ascent(18) - font.get_height(18) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var s := 30.0
	match kind:
		"step_screen":  # an open square that is tapped, and a screen
			var o := c - Vector2(s, s * 0.5)
			_floor(o, s, 2, [])
			Art.screen(self, _sq(o, s, 0), pal["screen"], pal["lattice"])
			Art.ring(self, _sq(o, s, 1).get_center(), s * 0.36)
		"step_wind":  # three rooms in a row and the wind through them
			var o := c - Vector2(s * 1.5, s * 0.5)
			_floor(o, s, 3, [1, 2])
			Art.wind(self, o + Vector2(s * 0.2, s * 0.5), o + Vector2(s * 2.55, s * 0.5), pal["wind"], pal["wind_edge"], 0.0, 2.5)
		"step_room":  # a room of four with a 1 and its screen
			var o := c - Vector2(s, s)
			_floor(o, s, 2, [], 2)
			Art.screen(self, _sq(o, s, 1, 1), pal["screen"], pal["lattice"])
			draw_circle(_sq(o, s, 0, 0).get_center(), 11.0, pal["ink"], true, -1.0, true)
			_number(_sq(o, s, 0, 0).get_center(), "1", pal["floor"])
		"step_apart":  # two screens corner to corner
			var o := c - Vector2(s, s)
			_floor(o, s, 2, [], 2)
			Art.screen(self, _sq(o, s, 0, 0), pal["screen"], pal["lattice"])
			Art.screen(self, _sq(o, s, 1, 1), pal["screen"], pal["lattice"])
		"step_floor":  # a corner shut in by two screens
			var o := c - Vector2(s * 1.5, s)
			_floor(o, s, 3, [], 2)
			Art.hatch(self, _sq(o, s, 0, 0), Color(pal["mark"], 0.9))
			Art.screen(self, _sq(o, s, 1, 0), pal["screen"], pal["lattice"])
			Art.screen(self, _sq(o, s, 0, 1), pal["screen"], pal["lattice"])
		"wind":
			_floor(c - Vector2(27, 15), 18.0, 3, [1, 2])
			Art.wind(self, c + Vector2(-22, -6), c + Vector2(17, -6), pal["wind"], pal["wind_edge"], 0.0, 2.5)
		"number_met":
			_floor(c - Vector2(15, 15), 30.0, 1, [])
			draw_circle(c, 11.0, pal["ink"], true, -1.0, true)
			_number(c, "2", pal["floor"])
		"number_over":
			_floor(c - Vector2(15, 15), 30.0, 1, [])
			_number(c, "2", pal["mark"])
			draw_line(c + Vector2(-11, 11), c + Vector2(11, 11), pal["mark"], 3.0, true)
		"dot":
			_floor(c - Vector2(15, 15), 30.0, 1, [])
			Art.dot(self, c, 6.0, pal["ink"], false)
		"mark":
			_floor(c - Vector2(15, 15), 30.0, 1, [])
			Art.dot(self, c, 6.0, pal["ink"], true)
		"shut":
			_floor(c - Vector2(15, 15), 30.0, 1, [])
			Art.hatch(self, Rect2(c - Vector2(15, 15), Vector2(30, 30)), Color(pal["mark"], 0.9))
		"switch":
			var r := Rect2(c - Vector2(26, 11), Vector2(22, 22))
			draw_rect(r.grow(4.0), pal["glow"])
			draw_rect(r.grow(4.0), pal["ink"], false, 2.0)
			Art.screen(self, r, pal["screen"], pal["lattice"])
			Art.dot(self, c + Vector2(17, 0), 6.0, pal["ink"], true)
		"hint", "undo", "clear", "boards":
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], true)
