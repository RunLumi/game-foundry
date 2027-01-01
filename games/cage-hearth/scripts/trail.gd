extends Button
## Ten boards as ten tiles on the stove: glazed when done, half fired when begun, dry clay when
## still ahead. Pressing them opens the books.

const Glaze = preload("res://scripts/glaze.gd")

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
	for i in marks.size():
		Glaze.mark(self, str(marks[i]), Vector2(step * (i + 0.5), size.y * 0.5), u, first + i)
