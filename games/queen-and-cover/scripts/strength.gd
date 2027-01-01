extends HSlider
## How hard: a wedge that fills up. It stays where it was left, so a stroke can be repeated exactly or a little softer.

var pal: Dictionary = {}


func _init() -> void:
	min_value = 0.0
	max_value = 100.0
	step = 1.0
	custom_minimum_size = Vector2(200, 48)
	focus_mode = Control.FOCUS_ALL
	var clear := StyleBoxEmpty.new()
	for k in ["slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(k, clear)
	var none := ImageTexture.create_from_image(Image.create(30, 30, false, Image.FORMAT_RGBA8))
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		add_theme_icon_override(k, none)
	value_changed.connect(func(_v: float) -> void: queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if pal.is_empty():
		return
	var a := 15.0
	var b := size.x - 15.0
	var foot := size.y * 0.5 + 12.0
	var at := lerpf(a, b, value / 100.0)
	var tall := func(x: float) -> float: return lerpf(4.0, 24.0, (x - a) / (b - a))
	var faint := 0.45 if not editable else 1.0
	draw_colored_polygon(PackedVector2Array([Vector2(a, foot), Vector2(a, foot - 4.0), Vector2(b, foot - 24.0), Vector2(b, foot)]), Color(pal["guide"], 0.35 * faint))
	if at > a + 1.0:
		draw_colored_polygon(PackedVector2Array([Vector2(a, foot), Vector2(a, foot - 4.0), Vector2(at, foot - tall.call(at)), Vector2(at, foot)]), Color(pal["main"], faint))
	for k in range(1, 10):
		var x := lerpf(a, b, k / 10.0)
		draw_line(Vector2(x, foot), Vector2(x, foot - tall.call(x)), pal["ground"], 2.0)
	var mid := Vector2(at, size.y * 0.5)
	if has_focus() and get_viewport().gui_get_focus_owner() == self and Input.get_connected_joypads().size() + int(get_meta(&"keys", false)) > 0:
		draw_arc(mid, 20.0, 0.0, TAU, 32, pal["ink"], 3.0, true)
	draw_circle(mid, 15.0, Color(pal["ink"], faint), true, -1.0, true)
	draw_circle(mid, 12.5, pal["panel"], true, -1.0, true)
	draw_circle(mid, 5.0, Color(pal["main"], faint), true, -1.0, true)
