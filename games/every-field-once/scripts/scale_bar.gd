extends Control
## How far the road has come, drawn as the scale bar of a survey map: one length for every field, filled when the
## road calls there. The same is said in words by the clerk. On paper, so that it reads over any land.

var total := 1
var reached := 0
var pal: Dictionary = {}


func show_state(n: int, of: int) -> void:
	total = maxi(1, of)
	reached = n
	queue_redraw()


func _draw() -> void:
	if not pal.is_empty():
		paint(self, Rect2(Vector2(0, size.y * 0.5 - 15.0), Vector2(size.x, 30.0)), reached, total, pal)


static func paint(item: CanvasItem, r: Rect2, n: int, of: int, pal: Dictionary) -> void:
	item.draw_rect(r, pal["panel"])
	item.draw_rect(r, pal["ink"], false, 1.5)
	var bar := r.grow_individual(-9.0, -9.0, -9.0, -9.0)
	var step := bar.size.x / of
	for k in of:
		var part := Rect2(bar.position + Vector2(step * k, 0.0), Vector2(step, bar.size.y))
		if k < n:
			item.draw_rect(part, pal["main"])
		if k > 0:
			item.draw_line(part.position + Vector2(0, -3), part.position + Vector2(0, bar.size.y + 3), pal["panel"] if k < n else pal["ink"], 1.5)
	item.draw_rect(bar, pal["ink"], false, 2.0)
