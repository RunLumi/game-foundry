extends Control
## The small drawings in the "?" sheet, made of the same cork, paper and pins as the boards.

const Art = preload("res://scripts/art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Tray = preload("res://scripts/tray.gd")

var kind := ""
var pal: Dictionary = {}


func _cork(r: Rect2) -> void:
	Art.cork(self, r, pal["cork"], pal["grain"], 3)
	draw_rect(r, Art.EDGE, false, 2.0)


## Squares of paper, `s` wide, from `o`; `cells` are [x, y]. With a dark edge all round.
func _paper(o: Vector2, s: float, cells: Array, paper: int, light: bool = false) -> void:
	var fill: Color = pal["papers"][paper]
	var has := {}
	for c in cells:
		has[Vector2i(c[0], c[1])] = true
	for sq in has:
		draw_rect(Rect2(o + Vector2(sq) * s, Vector2(s, s)), fill.lightened(0.35) if light else fill)
	for sq in has:
		var r := Rect2(o + Vector2(sq) * s, Vector2(s, s))
		if not has.has(sq + Vector2i(1, 0)):
			draw_line(Vector2(r.end.x, r.position.y), r.end, Art.EDGE, 2.5)
		if not has.has(sq + Vector2i(-1, 0)):
			draw_line(r.position, Vector2(r.position.x, r.end.y), Art.EDGE, 2.5)
		if not has.has(sq + Vector2i(0, 1)):
			draw_line(Vector2(r.position.x, r.end.y), r.end, Art.EDGE, 2.5)
		if not has.has(sq + Vector2i(0, -1)):
			draw_line(r.position, Vector2(r.end.x, r.position.y), Art.EDGE, 2.5)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var full := Rect2(Vector2(1, 1), size - Vector2(2, 2))
	var s := 26.0
	match kind:
		"step_pin":  # a chosen pin and the square beside it that is tapped
			_cork(full)
			_paper(Vector2(c.x - s * 1.5, c.y - s * 0.5), s, [[1, 0]], 0, true)
			Art.pin(self, c, 5.0, pal["pin"], true)
			Art.ring(self, c + Vector2(s, 0), s * 0.36)
		"step_twin":  # the square that was tapped and its twin, with the line between them
			_cork(full)
			_paper(Vector2(c.x - s * 1.5, c.y - s * 0.5), s, [[0, 0], [1, 0], [2, 0]], 0, true)
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), Color.WHITE, 3.0, true)
			Art.pin(self, c, 5.0, pal["pin"])
		"step_turn":  # an S of paper and the arrow of its half turn
			_cork(full)
			_paper(Vector2(c.x - s * 1.5, c.y - s * 1.5), s, [[1, 0], [2, 0], [1, 1], [0, 2], [1, 2]], 2)
			Art.pin(self, c, 5.0, pal["pin"])
			draw_arc(c, s * 1.45, -PI * 0.42, PI * 0.30, 24, Color.WHITE, 3.0, true)
			var tip := c + Vector2.from_angle(PI * 0.30) * s * 1.45
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -3), tip + Vector2(6, -5), tip + Vector2(-2, 8)]), Color.WHITE)
		"step_full":  # three papers that cover everything
			_cork(full)
			var o := Vector2(c.x - s * 1.5, c.y - s * 1.5)
			_paper(o, s, [[0, 0], [1, 0], [2, 0]], 0)
			_paper(o, s, [[0, 1], [0, 2]], 1)
			_paper(o, s, [[1, 1], [2, 1], [1, 2], [2, 2]], 3)
			Art.pin(self, o + Vector2(1.5, 0.5) * s, 4.5, pal["pin"])
			Art.pin(self, o + Vector2(0.5, 2.0) * s, 4.5, pal["pin"])
			Art.pin(self, o + Vector2(2.0, 2.0) * s, 4.5, pal["pin"])
		"pin":
			_cork(full)
			draw_line(Vector2(c.x, 1), Vector2(c.x, size.y - 1), Color(Art.EDGE, 0.25), 1.0)
			Art.pin(self, c, 7.0, pal["pin"])
		"chosen":
			_cork(full)
			_paper(c - Vector2(15, 15), 30.0, [[0, 0]], 1, true)
			Art.pin(self, c, 5.0, pal["pin"], true)
		"away":
			_cork(full)
			_paper(c - Vector2(15, 15), 30.0, [[0, 0]], 4)
			Art.hatch(self, Rect2(c - Vector2(15, 15), Vector2(30, 30)), Color(Art.EDGE, 0.55))
		"swatch":
			draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), pal["papers"][3])
			draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), Art.EDGE, false, 2.5)
			Art.pin(self, c, 5.0, pal["pin"])
		"hint", "undo", "clear", "boards":
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], true)
