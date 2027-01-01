extends Control
## Beside the tools: the paper of the pin that is chosen, or an empty outline when none is.

const Art = preload("res://scripts/art.gd")

var paper := Color(0, 0, 0, 0)  # alpha 0: no pin chosen
var pin := Color.RED
var ink := Color.BLACK


func _draw() -> void:
	var s := minf(size.y * 0.78, size.x * 0.6)
	var r := Rect2(size / 2.0 - Vector2(s, s) / 2.0, Vector2(s, s))
	if paper.a <= 0.0:
		for k in 4:
			var a: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][k]
			var b: Vector2 = [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position][k]
			draw_dashed_line(a, b, Color(ink, 0.55), 2.0, 6.0, true, true)
		return
	draw_rect(r.grow(1.0), Color(0, 0, 0, 0.2))
	draw_rect(r, paper)
	draw_rect(r, Art.EDGE, false, 2.5)
	Art.pin(self, r.get_center(), s * 0.17, pin)
