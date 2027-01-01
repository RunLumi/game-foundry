extends Control
## The small pictures in the "?" sheet, made of the same things as the box.

const Pictures = preload("res://scripts/pictures.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := ""
var pal: Dictionary = {}


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true


func _ground() -> void:
	draw_style_box(Look.box(pal["well"], 8, pal["box"], 3), Rect2(Vector2.ZERO, size))


func _plate(n: int, row: int, x: float, w: float, tint: Color = Color.WHITE) -> void:
	var tall := w * Pictures.PLATE.y / Pictures.PLATE.x
	Pictures.plate(self, n, row, Rect2(x, (size.y - tall) / 2.0, w, tall), tint)


func _die(value: int, turn: int, c: Vector2, w: float) -> void:
	Pictures.die(self, value, turn, Rect2(c - Vector2(w, w) / 2.0, Vector2(w, w)))


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var down := Color(0.50, 0.40, 0.42)
	match kind:
		"step_roll":
			_ground()
			_die(5, 0, c - Vector2(24, 0), 50)
			_die(4, 1, c + Vector2(24, 0), 50)
		"step_put":
			_ground()
			for i in 2:
				_plate(4 + i, Pictures.CHOSEN, 6 + i * 46, 46)
		"step_one":
			_ground()
			for i in 2:
				_plate(7 + i, Pictures.DOWN, 3 + i * 30, 30, down)
			_die(3, 0, Vector2(82, c.y), 38)
		"step_end":
			_ground()
			_plate(1, Pictures.STANDING, 4, 32)
			_plate(8, Pictures.STANDING, 36, 32)
			_plate(9, Pictures.DOWN, 68, 32, down)
		"standing", "chosen", "dim", "down", "ringed":
			_ground()
			var w := 31.0
			_plate(6, {"chosen": Pictures.CHOSEN, "down": Pictures.DOWN}.get(kind, Pictures.STANDING), c.x - w / 2.0, w,
				down if kind == "down" else Color(0.66, 0.62, 0.64) if kind == "dim" else Color.WHITE)
			if kind == "ringed":
				draw_style_box(Look.box(Color(0, 0, 0, 0), 7, pal["glow"], 4), Rect2(c.x - w / 2.0 - 2, c.y - 23, w + 4, 46))
		"dial":
			draw_circle(c, 23, Color("#8A6425"), true, -1.0, true)
			draw_circle(c, 22, Color("#DDB25C"), true, -1.0, true)
			draw_circle(c, 18, Color("#FFFBEF"), true, -1.0, true)
			for k in 7:
				var a := lerpf(PI * 0.8, PI * 2.2, k / 7.0)
				draw_arc(c, 14, a + 0.03, a + 0.57, 4, Color("#3F9BD0").lerp(Color("#27333F"), k / 6.0), 2.0 + k * 0.5, true)
			draw_line(c, c + Vector2.from_angle(PI * 1.3) * 13, Color("#C8321F"), 3.0, true)
		"slip":
			_ground()
			draw_style_box(Look.box(pal["glow"], 4), Rect2(9, 7, 22, 34))
			draw_style_box(Look.box(Color("#FFF8E8"), 4), Rect2(36, 12, 15, 24))
			for y in [14, 20]:
				draw_line(Vector2(15, y + 7), Vector2(25, y + 7), Color("#12283F"), 2.4, true)
			draw_line(Vector2(40, 24), Vector2(47, 24), Color("#12283F"), 2.0, true)
		_:
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["glow"], true)
