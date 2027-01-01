extends Button
## Ten boards as ten beads on a string: clear when done, half clear when begun, cloudy when still
## ahead. Pressing them opens the books.

const Amber = preload("res://scripts/amber.gd")
const P = preload("res://scripts/palette.gd")

var marks: Array = []
var first := 0


func show_marks(new_marks: Array, start: int, spoken: String) -> void:
	marks = new_marks
	first = start
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	if marks.is_empty():
		return
	var step := size.x / marks.size()
	var u := minf(step - 9.0, size.y - 14.0)
	draw_line(Vector2(step * 0.5, size.y * 0.5), Vector2(size.x - step * 0.5, size.y * 0.5), P.EDGE, 2.0)
	for i in marks.size():
		Amber.mark(self, str(marks[i]), Vector2(step * (i + 0.5), size.y * 0.5), u, first + i)
