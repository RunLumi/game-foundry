extends Button
## A button that draws its own mark, so no state rests on colour alone and no icon rests on a
## font: a grid square (found, peeked, wrong, in hand), or an icon (erase, peek, guide, help,
## close, previous, next).

var mark := ""  # "", "found", "peeked", "wrong", or an icon name
var ink := Color.BLACK
var ringed := false  # the square the next letter goes to


func set_mark(value: String, colour: Color, ring: bool = false) -> void:
	mark = value
	ink = colour
	ringed = ring
	queue_redraw()


## The colour the text is drawn in, so the icon follows High contrast.
func _mark_ink() -> Color:
	if has_theme_color_override(&"font_color"):
		return get_theme_color(&"font_color")
	return ink


func _draw() -> void:
	var c := _mark_ink()
	var s := size
	var mid := s / 2.0
	var r := minf(s.x, s.y)
	var w := maxf(2.0, r * 0.055)
	if ringed:
		draw_rect(Rect2(Vector2(2, 2), s - Vector2(4, 4)), c, false, maxf(3.0, r * 0.075))
	match mark:
		"found":  # an inked line under the letter
			draw_line(Vector2(s.x * 0.22, s.y - r * 0.12), Vector2(s.x * 0.78, s.y - r * 0.12), c, w)
		"peeked":  # a small eye in the corner
			_eye(Vector2(s.x - r * 0.2, r * 0.18), r * 0.13, c)
		"wrong":  # a stroke across the corner
			draw_line(Vector2(s.x - r * 0.34, r * 0.08), Vector2(s.x - r * 0.08, r * 0.34), c, w * 1.4)
		"erase":
			var h := r * 0.22
			var shape := PackedVector2Array([mid + Vector2(-r * 0.32, 0), mid + Vector2(-r * 0.12, -h),
				mid + Vector2(r * 0.3, -h), mid + Vector2(r * 0.3, h), mid + Vector2(-r * 0.12, h), mid + Vector2(-r * 0.32, 0)])
			draw_polyline(shape, c, w, true)
			var k := r * 0.09
			var x := mid + Vector2(r * 0.08, 0)
			draw_line(x + Vector2(-k, -k), x + Vector2(k, k), c, w, true)
			draw_line(x + Vector2(-k, k), x + Vector2(k, -k), c, w, true)
		"peek":
			_eye(mid, r * 0.3, c)
		"guide":  # an open field book
			var top := mid.y - r * 0.2
			var bottom := mid.y + r * 0.22
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([Vector2(mid.x, top + r * 0.05), Vector2(mid.x + side * r * 0.3, top - r * 0.03),
					Vector2(mid.x + side * r * 0.3, bottom - r * 0.07), Vector2(mid.x, bottom)]), c, w, true)
			draw_line(Vector2(mid.x, top + r * 0.05), Vector2(mid.x, bottom), c, w)
		"close":
			var k := r * 0.18
			draw_line(mid + Vector2(-k, -k), mid + Vector2(k, k), c, w * 1.2, true)
			draw_line(mid + Vector2(-k, k), mid + Vector2(k, -k), c, w * 1.2, true)
		"previous", "next":
			var d := -1.0 if mark == "previous" else 1.0
			draw_polyline(PackedVector2Array([mid + Vector2(-d * r * 0.09, -r * 0.17), mid + Vector2(d * r * 0.1, 0),
				mid + Vector2(-d * r * 0.09, r * 0.17)]), c, w * 1.3, true)


func _eye(at: Vector2, reach: float, colour: Color) -> void:
	var lid := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var x := lerpf(-reach, reach, t)
		var y := sin(t * PI) * reach * 0.62
		lid.append(at + Vector2(x, -y))
		low.append(at + Vector2(x, y))
	var line := maxf(1.5, reach * 0.16)
	draw_polyline(lid, colour, line, true)
	draw_polyline(low, colour, line, true)
	draw_circle(at, reach * 0.26, colour)
