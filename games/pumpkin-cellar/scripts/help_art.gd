extends Control
## The small pictures in the "?" sheet, made of the same things as the gardens.

const Pictures = preload("res://scripts/pictures.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

const EDGE := Color("#2C1A10")
const CREAM := Color("#FFF3DC")

var kind := ""
var pal: Dictionary = {}


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true


func _floor(part: int) -> void:
	var tex := Pictures.get_one("floor_%d" % part)
	draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), Rect2(Vector2(70, 70), size * 1.4))


func _dot(c: Vector2, r: float) -> void:
	draw_circle(c, r + 2.0, EDGE, true, -1.0, true)
	draw_circle(c, r, CREAM, true, -1.0, true)


func _arrow(a: Vector2, b: Vector2) -> void:
	var d := (b - a).normalized()
	for w in [[7.0, EDGE], [3.5, CREAM]]:
		draw_line(a, b, w[1], w[0], true)
		draw_polyline(PackedVector2Array([b - d.rotated(0.6) * 12.0, b, b - d.rotated(-0.6) * 12.0]), w[1], w[0], true)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	match kind:
		"step_pull":
			_floor(0)
			Pictures.draw(self, "rollx_0", Vector2(28, 52), 50)
			_arrow(Vector2(54, 50), Vector2(88, 50))
		"step_push":
			_floor(0)
			Pictures.draw(self, "badger_1", Vector2(30, 52), 52)
			Pictures.draw(self, "rollx_0", Vector2(76, 52), 50)
		"step_hole":
			_floor(0)
			Pictures.draw(self, "home_0", Vector2(28, 50), 48)
			Pictures.draw(self, "hatch_0", Vector2(77, 50), 48)
		"step_stuck":
			_floor(0)
			for p in [Vector2(20, 20), Vector2(62, 14), Vector2(104, 18), Vector2(18, 64)]:
				Pictures.draw(self, "thing_0", p, 46)
			Pictures.draw(self, "rollx_0", Vector2(64, 60), 46)
			draw_circle(Vector2(82, 42), 9.5, Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(82, 42), 8.0, Color("#B3201A"), true, -1.0, true)
			for k in [Vector2(1, 1), Vector2(1, -1)]:
				draw_line(Vector2(82, 42) - k * 3.4, Vector2(82, 42) + k * 3.4, Color.WHITE, 2.4, true)
		"pumpkin", "home", "hole", "wall":
			_floor(0)
			Pictures.draw(self, {"pumpkin": "rollx_0", "home": "home_0", "hole": "hatch_0", "wall": "thing_1"}[kind], c + Vector2(0, 2), 44)
		"dot":
			_floor(0)
			_dot(c, 7.0)
		"ring":
			_floor(0)
			draw_arc(c, 18, 0, TAU, 40, EDGE, 8.0, true)
			draw_arc(c, 18, 0, TAU, 40, Color("#FFD45E"), 4.0, true)
		_:
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], true)
