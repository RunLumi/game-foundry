extends Button
## One house in the list of all houses, drawn small: its outline, its windows (lit, or dark when it sleeps),
## its number, and a moon when it was put to sleep in the fewest presses.

const Save = preload("res://scripts/save.gd")

var mask := ""
var how := 0
var here := false
var number := 1
var pal: Dictionary = {}
var font: Font
var number_px := 16


func _draw() -> void:
	var rows := mask.split("/")
	var w := rows[0].length()
	var h := rows.size()
	var label_h := float(number_px) + 6.0
	var u := floorf(minf((size.x - 12.0) / w, (size.y - label_h - 14.0) / h))
	var o := Vector2(floorf((size.x - w * u) / 2.0), size.y - label_h - h * u)
	if here:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), pal["main"], false, 3.0)
	for x in w:
		var top := h
		for y in h:
			if rows[y][x] == "#":
				top = mini(top, y)
		if top == h:
			continue
		draw_rect(Rect2(o.x + x * u, o.y + top * u - 2.0, u, (h - top) * u + 2.0), pal["wall"])
		draw_rect(Rect2(o.x + x * u - 1.0, o.y + top * u - 5.0, u + 2.0, 3.0), pal["roof"])
		for y in range(top, h):
			if rows[y][x] == "#":
				var r := Rect2(o.x + x * u + 1.5, o.y + y * u + 1.5, u - 3.0, u - 3.0)
				draw_rect(r, pal["lit"] if how == 0 else pal["dark"])
				if how != 0:
					draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), pal["slat"], 1.0)
	if how == Save.FEWEST:
		var c := Vector2(size.x - 11.0, 11.0)
		draw_circle(c, 7.0, pal["ink"])
		draw_circle(c + Vector2(3.5, -2.5), 6.0, pal["ground"])
	var text := str(number)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px).x
	draw_string(font, Vector2((size.x - wide) / 2.0, size.y - 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px, pal["ink"])
