extends Control
## Small drawings for the "?" sheet and the map, made with the game's own birds and marks.

const Bird = preload("res://scripts/bird.gd")

## Kinds: step_touch, step_score, step_lift, lamps, chalk, ring, post, bell, string, bird1 to bird5.
var kind := "ring"
var pal: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	if kind.begins_with("bird"):
		draw_circle(c, size.y * 0.5, pal["table"], true, -1.0, true)
		Bird.paint(self, c, size.y * 0.42, Vector2(0, 1), int(kind.right(1)))
		return
	var b := StyleBoxFlat.new()
	b.bg_color = pal["rail"] if kind == "lamps" else (pal["ground"] if kind == "string" else pal["table"])
	b.set_corner_radius_all(10)
	b.border_color = pal["rail"]
	b.set_border_width_all(2)
	draw_style_box(b, Rect2(Vector2.ZERO, size))
	match kind:
		"step_touch":
			Bird.paint(self, Vector2(c.x, size.y * 0.33), 21.0, Vector2(0, -1), 0)
			_finger(Vector2(c.x, size.y * 0.74), true)
		"step_score":
			draw_rect(Rect2(c.x - 26, 0, 52, 11), pal["mouth"])
			for x in [c.x - 26, c.x + 26]:
				draw_circle(Vector2(x, 11), 3.5, pal["brass"], true, -1.0, true)
			_puck(Vector2(c.x + 6, 27), 8.0)
			for k in 3:
				draw_line(Vector2(c.x - 1 - k * 3.4, 41 + k * 6), Vector2(c.x - 2.6 - k * 3.4, 44 + k * 6), pal["chalk"], 2.4, true)
			Bird.paint(self, Vector2(c.x - 14, size.y * 0.8), 17.0, Vector2(0.35, -1).normalized(), 0)
		"step_lift":
			_ring(Vector2(c.x - 18, c.y), 25.0)
			Bird.paint(self, Vector2(c.x - 18, c.y), 18.0, Vector2(0.8, -1).normalized(), 0)
			_puck(Vector2(c.x + 14, 18), 7.0)
			_finger(Vector2(c.x + 28, size.y * 0.66), false)
		"lamps":
			for k in 4:
				var at := Vector2(size.x * (k + 0.5) / 4.0, c.y)
				if k < 2:
					draw_circle(at, 9.0, Color(pal["lamp_on"], 0.3), true, -1.0, true)
					draw_circle(at, 5.5, pal["lamp_on"], true, -1.0, true)
				else:
					draw_circle(at, 4.6, pal["lamp_off"], false, 2.0, true)
		"chalk":
			var pts := [Vector2(8, 36), Vector2(20, 26), Vector2(32, 15), Vector2(40, 8), Vector2(52, 20)]
			for k in 4:
				draw_line(pts[k], (pts[k] as Vector2).lerp(pts[k + 1], 0.68), pal["chalk"], 3.0, true)
			draw_circle(pts[0], 4.0, pal["chalk"], false, 2.0, true)
		"ring":
			_ring(c, 16.0)
		"post":
			draw_circle(Vector2(18, c.y), 10.0, pal["post"], true, -1.0, true)
			draw_circle(Vector2(18, c.y), 7.0, pal["post"].lightened(0.18), true, -1.0, true)
			draw_line(Vector2(37, 34), Vector2(51, 14), pal["post"], 7.0, true)
			for p in [Vector2(37, 34), Vector2(51, 14)]:
				draw_circle(p, 3.5, pal["post"], true, -1.0, true)
		"bell":
			draw_circle(c, 14.0, pal["post"], true, -1.0, true)
			draw_circle(c, 12.0, pal["bell"], true, -1.0, true)
			draw_arc(c, 8.0, 0, TAU, 28, pal["post"], 1.6, true)
			draw_circle(c, 3.0, pal["post"], true, -1.0, true)
		"string":
			draw_line(Vector2(2, 9), Vector2(size.x - 2, 9), pal["ink"], 1.4, true)
			draw_circle(Vector2(15, 15), 9.0, Color(pal["lamp_on"], 0.35), true, -1.0, true)
			draw_circle(Vector2(15, 15), 5.5, pal["lamp_on"], true, -1.0, true)
			draw_circle(Vector2(45, 15), 5.0, pal["soft"], false, 1.8, true)
			draw_rect(Rect2(2, size.y - 8, size.x - 4, 6), pal["plank"])
			Bird.stand(self, Vector2(28, size.y - 5), 28.0, -1.0, 4)


func _ring(at: Vector2, r: float) -> void:
	for k in 12:
		var a := TAU * k / 12.0
		draw_arc(at, r, a, a + TAU / 20.0, 6, pal["ring"], 3.0, true)


func _puck(at: Vector2, r: float) -> void:
	draw_circle(at, r, pal["puck"], true, -1.0, true)
	draw_circle(at, r * 0.8, pal["puck_top"], true, -1.0, true)


## A fingertip seen from above: pressed (with a mark round it) or lifted (with an arrow).
func _finger(at: Vector2, down: bool) -> void:
	var skin := Color("#E9B48C")
	var edge := Color("#8A5A38")
	draw_line(at, at + Vector2(0, 40), edge, 21.0, true)
	draw_circle(at, 10.5, edge, true, -1.0, true)
	draw_line(at, at + Vector2(0, 40), skin, 18.0, true)
	draw_circle(at, 9.0, skin, true, -1.0, true)
	Bird.oval(self, at - Vector2(0, 2), 5.0, 6.0, 0.0, Color("#F7DCC6"))
	if not down:
		var top := at + Vector2(0, -19)
		draw_line(top + Vector2(0, 6), top + Vector2(0, -8), pal["leaf"], 3.0, true)
		draw_polyline(PackedVector2Array([top + Vector2(-6, -2), top + Vector2(0, -9), top + Vector2(6, -2)]), pal["leaf"], 3.0, true)
