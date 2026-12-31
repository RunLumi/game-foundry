extends Button
## One of the six numbers to claim: a die, with a bar under the chosen one.

const Art = preload("res://scripts/art.gd")

var value := 1
var chosen := false
var wild := false
var pal: Dictionary = {}


func _draw() -> void:
	if pal.is_empty():
		return
	var s := minf(size.x - 12.0, size.y - 14.0)
	var r := Rect2((size.x - s) / 2.0, 5.0, s, s)
	Art.die(self, r, value, wild)
	if chosen:
		draw_rect(Rect2(r.position.x, size.y - 7.0, s, 4.0), pal["on_main"])
	if disabled:
		draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 3)), Color(pal["ground"], 0.62))
