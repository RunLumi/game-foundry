extends Control
## The small drawings of the help page. Each is made of the same shapes as the street itself.

var kind := ""
var pal: Dictionary = {}
var _box := StyleBoxFlat.new()


func _rr(r: Rect2, fill: Color, radius: float) -> void:
	_box.bg_color = fill
	_box.set_corner_radius_all(int(radius))
	draw_style_box(_box, r)


func _win(r: Rect2, lit: bool, pot: bool = false) -> void:
	_rr(r, pal["frame"], 4)
	var p := r.grow(-3)
	_rr(p, pal["lit"] if lit else pal["dark"], 2)
	if lit:
		draw_colored_polygon(PackedVector2Array([p.position, p.position + Vector2(p.size.x * 0.4, 0), p.position + Vector2(0, p.size.y * 0.6)]), pal["curtain"])
		draw_colored_polygon(PackedVector2Array([Vector2(p.end.x, p.position.y), Vector2(p.end.x - p.size.x * 0.4, p.position.y), Vector2(p.end.x, p.position.y + p.size.y * 0.6)]), pal["curtain"])
	else:
		for k in 4:
			var y := p.position.y + p.size.y * (k + 0.5) / 4.0
			draw_line(Vector2(p.position.x + 2, y), Vector2(p.end.x - 2, y), pal["slat"], 2.0)
	if pot:
		var foot := Vector2(r.get_center().x, r.end.y)
		draw_circle(foot + Vector2(0, -r.size.y * 0.42), r.size.y * 0.13, pal["bloom"])
		draw_circle(foot + Vector2(-r.size.y * 0.13, -r.size.y * 0.32), r.size.y * 0.1, pal["bloom"])
		draw_circle(foot + Vector2(r.size.y * 0.13, -r.size.y * 0.32), r.size.y * 0.1, pal["bloom"])
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-r.size.y * 0.17, -r.size.y * 0.24), foot + Vector2(r.size.y * 0.17, -r.size.y * 0.24), foot + Vector2(r.size.y * 0.11, 0), foot + Vector2(-r.size.y * 0.11, 0)]), pal["pot"])


## Three by three windows on a wall; `lit` and `pots` are lists of squares 0..8, `ring` one square or -1.
func _front(lit: Array, pots: Array = [], ring: int = -1, moon: bool = false) -> void:
	var u := floorf(minf(size.x / 3.4, size.y / 3.5))
	var o := Vector2((size.x - 3 * u) / 2.0, size.y - 3 * u - 2.0)
	draw_rect(Rect2(o.x - 4, o.y - 3, 3 * u + 8, 3 * u + 5), pal["wall"])
	draw_colored_polygon(PackedVector2Array([Vector2(o.x - 8, o.y - 3), Vector2(o.x + u * 0.4, o.y - u * 0.4), Vector2(o.x + 2.6 * u, o.y - u * 0.4), Vector2(o.x + 3 * u + 8, o.y - 3)]), pal["roof"])
	for k in 9:
		_win(Rect2(o + Vector2(k % 3, k / 3) * u, Vector2(u, u)).grow(-3), lit.has(k), pots.has(k))
	if ring >= 0:
		draw_rect(Rect2(o + Vector2(ring % 3, ring / 3) * u, Vector2(u, u)), pal["ink"], false, 3.0)
	if moon:
		draw_circle(Vector2(size.x - 12, 10), 8.0, pal["ink"])
		draw_circle(Vector2(size.x - 8, 7), 7.0, pal["ground"])


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var ink: Color = pal["ink"]
	match kind:
		"step_press":
			_front([1, 3, 4, 5, 7], [], 4)
		"step_sleep":
			_front([], [4], -1, true)
		"step_pot":
			_front([0, 1, 3], [0], 0)
		"lit":
			_win(Rect2(c - Vector2(18, 20), Vector2(36, 40)), true)
		"dark":
			_win(Rect2(c - Vector2(18, 20), Vector2(36, 40)), false)
		"pot":
			_win(Rect2(c - Vector2(18, 20), Vector2(36, 40)), false, true)
		"ring":
			_win(Rect2(c - Vector2(15, 17), Vector2(30, 34)), true)
			draw_rect(Rect2(c - Vector2(21, 23), Vector2(42, 46)), ink, false, 3.0)
		"moon":
			draw_circle(c, 13.0, ink)
			draw_circle(c + Vector2(6, -4), 11.0, pal["ground"])
		"sign":
			_rr(Rect2(c - Vector2(24, 12), Vector2(48, 24)), pal["sign"], 5)
			draw_rect(Rect2(c - Vector2(24, 12), Vector2(48, 24)), pal["on_sign"], false, 2.0)
			draw_line(c + Vector2(-14, 0), c + Vector2(14, 0), pal["on_sign"], 3.0)
		"undo":
			draw_arc(c + Vector2(1, 2), 10.0, deg_to_rad(-200), deg_to_rad(70), 24, ink, 3.0, true)
			var tip := c + Vector2(1, 2) + Vector2.from_angle(deg_to_rad(-200)) * 10.0
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -1), tip + Vector2(5, -6), tip + Vector2(3, 7)]), ink)
		"again":
			draw_rect(Rect2(c + Vector2(-13, -9), Vector2(3.5, 18)), ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(2, -9), c + Vector2(2, 9)]), ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(3, 0), c + Vector2(13, -9), c + Vector2(13, 9)]), ink)
		"hint":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -8), c + Vector2(8, -8), c + Vector2(5, 6), c + Vector2(-5, 6)]), ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5.5, -6), c + Vector2(5.5, -6), c + Vector2(3.3, 4), c + Vector2(-3.3, 4)]), pal["lit"])
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -8), c + Vector2(0, -15), c + Vector2(10, -8)]), ink)
			draw_rect(Rect2(c + Vector2(-1.5, 6), Vector2(3, 9)), ink)
			draw_rect(Rect2(c + Vector2(-6, 14), Vector2(12, 3)), ink)
