extends Button
## The ten boards of a chapter as ten houses in a street: windows lit when done, a pointer above
## the house you are at, dark when open, a dot when still closed. Pressing it opens the map.
## On tall screens there is sky above it: stars, and a moon that crosses it over the whole journey.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const STARS := 34

var marks: Array = []
var hour := 0.0  # 0 on the first board, near 1 on the last


func show_marks(new_marks: Array, spoken: String) -> void:
	marks = new_marks
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	var step := size.x / maxf(1.0, marks.size())
	var ground := size.y - 5.0
	var width := clampf(minf(step - 5.0, size.y - 24.0), 22.0, 44.0)
	_sky(ground - width - 26.0)
	draw_line(Vector2(2, ground), Vector2(size.x - 2, ground), P.EDGE, 2.0, true)
	for i in marks.size():
		paint_mark(self, str(marks[i]), Vector2(step * (i + 0.5), ground - width * 0.44), width)


func _sky(room: float) -> void:
	if room < 24.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in STARS:
		var at := Vector2(rng.randf_range(4.0, size.x - 4.0), rng.randf_range(2.0, room))
		draw_circle(at, rng.randf_range(0.8, 1.7), Color(P.CREAM, rng.randf_range(0.35, 0.85)), true, -1.0, true)
	var r := clampf(room * 0.28, 10.0, 20.0)
	var c := Vector2(lerpf(r * 2.0, size.x - r * 2.0, hour), room * 0.62 - sin(hour * PI) * room * 0.24)
	var moon := PackedVector2Array()
	for i in 25:
		moon.append(c + Vector2.from_angle(-PI * 0.5 + PI * i / 24.0) * r)
	for i in 25:
		var a := PI * 0.5 - PI * i / 24.0
		moon.append(c + Vector2(cos(a) * r * 0.35, sin(a) * r))
	draw_colored_polygon(moon, P.FLAME)


## `c` is the middle of the house, `u` its width.
static func paint_mark(on: CanvasItem, mark: String, c: Vector2, u: float) -> void:
	var box := Rect2(c - Vector2.ONE * u * 0.5, Vector2.ONE * u)
	match mark:
		"done", "here_done":
			Icons.house(on, box, -1, "none", true, null)
		"open", "here":
			Icons.house(on, box, -1, "none", false, null)
		_:
			on.draw_circle(c + Vector2(0, u * 0.3), 3.0, P.MUTED, true, -1.0, true)
	if mark.begins_with("here"):
		var top := c - Vector2(0, u * 0.62)
		on.draw_colored_polygon(PackedVector2Array([top + Vector2(-7, -9), top + Vector2(7, -9), top]), P.LAMP)
