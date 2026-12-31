extends Control
## The small drawings in the "?" sheet, made of the same paper as the rooms.

const Palette = preload("res://scripts/palette.gd")
const Art = preload("res://scripts/art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

var kind := ""
var pal: Dictionary = {}


func _floor(r: Rect2) -> void:
	draw_rect(r, Palette.FLOORS[0][0])
	draw_rect(r, Art.EDGE, false, 2.0)


func _beam(points: Array) -> void:
	draw_polyline(PackedVector2Array(points), Color(pal["glow"], 0.45), 15.0, true)
	draw_polyline(PackedVector2Array(points), pal["beam"], 6.0, true)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var full := Rect2(Vector2(1, 1), size - Vector2(2, 2))
	match kind:
		"step_tap":
			_floor(full)
			_beam([Vector2(1, c.y), c, Vector2(c.x, 2)])
			Art.mirror(self, c, 48, -PI / 4.0)
			draw_arc(c, 32, 0, TAU, 40, Color.WHITE, 2.5, true)
		"step_cat":
			_floor(full)
			_beam([Vector2(1, c.y + 6), Vector2(66, c.y + 6)])
			Art.cat(self, Vector2(66, c.y + 6), 62, 1.0)
		"step_flowers":
			_floor(full)
			_beam([Vector2(1, c.y), Vector2(size.x - 2, c.y)])
			Art.flowers(self, c + Vector2(0, 4), 58, 1.0)
		"step_baby":
			_floor(full)
			_beam([Vector2(1, 14), Vector2(size.x - 2, 14)])
			Art.baby(self, Vector2(c.x, 54), 58, 0.0)
		"window":
			_floor(full)
			_beam([Vector2(6, c.y), Vector2(size.x - 2, c.y)])
			draw_rect(Rect2(1, c.y - 15, 9, 30), pal["sky"])
			draw_rect(Rect2(1, c.y - 15, 9, 30), Art.EDGE, false, 2.0)
		"mirror", "nailed", "glass":
			_floor(full)
			if kind == "glass":
				_beam([Vector2(1, c.y), Vector2(size.x - 2, c.y)])
				_beam([c, Vector2(c.x, 2)])
				Art.glass(self, c, 44, -PI / 4.0)
			else:
				_beam([Vector2(1, c.y), c, Vector2(c.x, 2)])
				Art.mirror(self, c, 44, -PI / 4.0, kind == "nailed")
		"furniture":
			_floor(full)
			_beam([Vector2(1, c.y), Vector2(c.x, c.y)])
			Art.furniture(self, c + Vector2(6, 0), 44, 1, 0.8)
		"hint", "undo", "clear", "rooms":
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], true)
