extends Button
## Ten boards as ten bulbs on a cable: lit when done, ringed where you are, half lit when begun.
## Pressing it opens the books.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")

var marks: Array = []
var light := P.GOLD


func show_marks(new_marks: Array, new_light: Color, spoken: String) -> void:
	marks = new_marks
	light = new_light
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	if marks.is_empty():
		return
	var step := size.x / marks.size()
	var top := size.y * 0.5 - 9.0
	var cable := PackedVector2Array()
	for k in 81:
		var x := size.x * k / 80.0
		cable.append(Vector2(x, top - 5.0 * absf(sin(PI * x / step))))
	draw_polyline(cable, P.EDGE, 2.0, true)
	for i in marks.size():
		paint_mark(self, str(marks[i]), Vector2(step * (i + 0.5), top + 11.0), 22.0, light)


## "done", "begun", "open", and the same with "here_" in front.
static func paint_mark(on: CanvasItem, mark: String, c: Vector2, u: float, light: Color = P.GOLD) -> void:
	var kind := mark.trim_prefix("here_")
	if mark.begins_with("here"):
		on.draw_arc(c, u * 0.62, 0.0, TAU, 32, P.CREAM, 2.5, true)
	on.draw_rect(Rect2(c + Vector2(-u * 0.14, -u * 0.55), Vector2(u * 0.28, u * 0.24)), P.EDGE)
	if kind == "done":
		for ring in [[0.62, 0.14], [0.48, 0.25]]:
			on.draw_circle(c, u * ring[0], Color(light, ring[1]), true, -1.0, true)
	on.draw_circle(c, u * 0.36, light if kind == "done" else P.PAGE, true, -1.0, true)
	if kind == "done":
		Icons.tick(on, c, u * 0.42, P.INK)
	else:
		on.draw_arc(c, u * 0.33, 0.0, TAU, 28, P.SHINE, 2.0, true)
		if kind == "begun":
			on.draw_circle(c, u * 0.16, light, true, -1.0, true)
