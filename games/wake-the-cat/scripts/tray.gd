extends Control
## The mirrors that are still to be placed, beside the tools.

const Art = preload("res://scripts/art.gd")

var left := 0
var all := 0
var ink := Color.BLACK


func _draw() -> void:
	if all <= 0:
		return
	var s := minf(size.y * 0.9, size.x / all)
	var x := (size.x - s * all) / 2.0 + s / 2.0
	for i in all:
		var c := Vector2(x + i * s, size.y / 2.0)
		if i < left:
			Art.mirror(self, c, s * 0.86, -PI / 4.0)
		else:  # out in the room
			draw_line(c + Vector2(-0.22, 0.22) * s, c + Vector2(0.22, -0.22) * s, Color(ink, 0.35), 2.0, true)
