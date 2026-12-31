extends Button
## The die: a real Button that rolls when it is your turn. Its pips are drawn, so no font is
## needed; the value is also its spoken name. A thick ring means "tap me". Ivory with a lit
## edge and a shaded foot, like the die on the icon.

const PIPS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.28, 0.28), Vector2(0.72, 0.72)],
	3: [Vector2(0.28, 0.28), Vector2(0.5, 0.5), Vector2(0.72, 0.72)],
	4: [Vector2(0.28, 0.28), Vector2(0.72, 0.28), Vector2(0.28, 0.72), Vector2(0.72, 0.72)],
	5: [Vector2(0.28, 0.28), Vector2(0.72, 0.28), Vector2(0.5, 0.5), Vector2(0.28, 0.72), Vector2(0.72, 0.72)],
	6: [Vector2(0.28, 0.26), Vector2(0.72, 0.26), Vector2(0.28, 0.5), Vector2(0.72, 0.5), Vector2(0.28, 0.74), Vector2(0.72, 0.74)],
}

var value := 0  # 0: nothing rolled yet in this game
var ready_to_roll := false
var pal: Dictionary = {}
var edge := Color.BLACK  # the colour of the side whose die it is
var _shown := 0
var _spin: Tween = null


func _init() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(64, 64)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)


func show_value(v: int, tumble: bool) -> void:
	if _spin != null:
		_spin.kill()
		_spin = null
	value = v
	_shown = v
	if tumble and v > 0 and is_inside_tree():
		_spin = create_tween()
		for i in 5:
			_spin.tween_callback(func() -> void:
				_shown = 1 + (v + i * 2) % 6
				queue_redraw())
			_spin.tween_interval(0.045)
		_spin.tween_callback(func() -> void:
			_shown = v
			queue_redraw())
	queue_redraw()


static func paint(ci: CanvasItem, rect: Rect2, v: int, face: Color, pip: Color, rim: Color, w: float) -> void:
	var radius := rect.size.x * 0.22
	var foot := rect.size.y * 0.07
	_slab(ci, rect, rim, radius)
	var body := rect.grow(-w)
	_slab(ci, body, face.darkened(0.2), radius - w)
	var top := Rect2(body.position, body.size - Vector2(0, foot))
	_slab(ci, top, face, radius - w)
	for p in PIPS.get(v, []):
		var at: Vector2 = top.position + top.size * p
		ci.draw_circle(at, rect.size.x * 0.085, pip, true, -1.0, true)
		ci.draw_arc(at, rect.size.x * 0.085, deg_to_rad(20.0), deg_to_rad(110.0), 8, Color(1, 1, 1, 0.5), maxf(0.8, rect.size.x * 0.014), true)


static func _slab(ci: CanvasItem, rect: Rect2, fill: Color, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	ci.draw_style_box(box, rect)


func _draw() -> void:
	if pal.is_empty():
		return
	var side := minf(size.x, size.y) - 8.0
	var rect := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	if ready_to_roll and not disabled:
		var halo := StyleBoxFlat.new()
		halo.draw_center = false
		halo.border_color = pal["ink"]
		halo.set_border_width_all(3)
		halo.set_corner_radius_all(int(side * 0.26))
		draw_style_box(halo, rect.grow(4.0))
	paint(self, rect, _shown, pal["die"], pal["pip"], edge if not disabled or value > 0 else pal["guide"], 3.0)
	if _shown == 0:
		# Nothing rolled yet: a small die corner turned up, so the square reads as a die.
		for p in PIPS[5]:
			draw_arc(rect.position + rect.size * p, rect.size.x * 0.07, 0.0, TAU, 16, pal["guide"], 1.5, true)
	if has_focus(true):
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = pal["ink"]
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(int(side * 0.3))
		draw_style_box(ring, rect.grow(7.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
