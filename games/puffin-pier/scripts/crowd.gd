extends Control
## The strip above the table: the boardwalk, a string of six lamps for this stretch of the pier (lit
## where you have won) and a puffin for each win, come to watch. After a goal they hop.

const Bird = preload("res://scripts/bird.gd")

var pal: Dictionary = {}
var lit: Array = [false, false, false, false, false, false]
var here := 0  # which of the six tables is open
var stretch := 0
var hop := 0.0  # 1 falling to 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true


func _draw() -> void:
	if pal.is_empty() or size.y < 12.0:
		return
	var w := size.x
	var h := size.y
	var deck := h * 0.72
	draw_rect(Rect2(0, h * 0.34, w, deck - h * 0.34), pal["sea"])
	for k in int(w / 46.0) + 1:
		var y := h * (0.44 + 0.13 * (k % 2))
		draw_arc(Vector2(k * 46.0 + 14.0, y + 7.0), 9.0, PI * 1.15, PI * 1.85, 8, pal["sea_line"], 1.6, true)
	draw_rect(Rect2(0, deck, w, h - deck), pal["plank"])
	for k in int(w / 22.0) + 1:
		draw_line(Vector2(k * 22.0 + 8.0, deck), Vector2(k * 22.0 + 4.0, h), pal["plank_line"], 1.2)
	draw_line(Vector2(0, deck), Vector2(w, deck), pal["plank_line"], 2.0)
	# The string of lamps.
	var cord := PackedVector2Array()
	for k in 49:
		var t := k / 48.0
		cord.append(Vector2(t * w, h * 0.06 + absf(sin(t * PI * 6.0)) * h * 0.1))
	draw_polyline(cord, pal["ink"], 1.4, true)
	for k in 6:
		var x := (k + 0.5) / 6.0 * w
		var c := Vector2(x, h * 0.16 + 5.0)
		var r := clampf(h * 0.075, 4.0, 8.0)
		if k == here:
			draw_arc(c, r + 4.0, 0, TAU, 24, pal["leaf"], 2.0, true)
		if lit[k]:
			draw_circle(c, r * 1.9, Color(pal["lamp_on"], 0.3), true, -1.0, true)
			draw_circle(c, r, pal["lamp_on"], true, -1.0, true)
			var up := sin(clampf(hop * 1.3 - k * 0.05, 0.0, 1.0) * PI) * h * 0.1
			Bird.stand(self, Vector2(x + (9.0 if k % 2 else -9.0), h * 0.93 - up), minf(h * 0.52, 58.0), -1.0 if x > w / 2.0 else 1.0, (stretch + k) % Bird.DRESSES)
		else:
			draw_circle(c, r, pal["ground"], true, -1.0, true)
			draw_circle(c, r, pal["soft"], false, 1.6, true)
