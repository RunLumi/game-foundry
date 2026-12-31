extends Button
## Ten boards as ten stars of a constellation, a different one for every ten: a gold star when done,
## a ring where you are, a small star when still ahead; gold lines join the ones that are done.
## Pressing it opens the books.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const DUST := 26

var marks: Array = []
var shape := 0


func show_marks(new_marks: Array, page: int, spoken: String) -> void:
	marks = new_marks
	shape = page
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97 + shape * 31
	for i in DUST:
		draw_circle(Vector2(rng.randf_range(4.0, size.x - 4.0), rng.randf_range(2.0, size.y - 2.0)),
			rng.randf_range(0.7, 1.4), Color(P.CREAM, rng.randf_range(0.25, 0.6)), true, -1.0, true)
	if marks.is_empty():
		return
	var step := size.x / marks.size()
	var room := minf(size.y - 28.0, 110.0)
	var points := PackedVector2Array()
	var height := rng.randf()
	for i in marks.size():
		points.append(Vector2(step * (i + 0.5), size.y * 0.5 + (height - 0.5) * room))
		height = fposmod(height + rng.randf_range(0.3, 0.7), 1.0)
	for i in points.size() - 1:
		var joined := str(marks[i]).ends_with("done") and str(marks[i + 1]).ends_with("done")
		draw_line(points[i], points[i + 1], P.GOLD if joined else Color(P.EDGE, 0.7), 2.0 if joined else 1.0, true)
	for i in marks.size():
		paint_mark(self, str(marks[i]), points[i], 22.0)


## "done", "begun", "open", and the same with "here_" in front.
static func paint_mark(on: CanvasItem, mark: String, c: Vector2, u: float) -> void:
	if mark.begins_with("here"):
		on.draw_circle(c, u * 0.62, P.PAGE, true, -1.0, true)
		on.draw_arc(c, u * 0.56, 0.0, TAU, 32, P.CREAM, 2.5, true)
	match mark.trim_prefix("here_"):
		"done":
			Icons.star(on, c, u * 0.46, P.GOLD)
		"begun":
			on.draw_circle(c, u * 0.2, P.PAGE, true, -1.0, true)
			on.draw_arc(c, u * 0.2, 0.0, TAU, 20, P.GOLD, 2.5, true)
		_:
			on.draw_circle(c, u * 0.15, P.MUTED, true, -1.0, true)
