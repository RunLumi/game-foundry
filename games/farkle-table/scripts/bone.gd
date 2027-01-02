extends Button
## One die: a picture from assets/dice/dice.png (six faces at rest, twelve rolling), still a real Button.
## `held`: set aside, raised with a brass ring. `marked`: the hint's choice, ring with a pointer.

const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const SHEET := preload("res://assets/dice/dice.png")
const CELL := 224.0
const ROLLING := 12

var value := 1
var held := false:
	set(v):
		if held != v:
			held = v
			_named()
var marked := false:
	set(v):
		marked = v
		_named()
var dull := false:
	set(v):
		dull = v
		queue_redraw()
var tilt := 0.0
var _frame := -1.0:
	set(v):
		_frame = v
		queue_redraw()
var _turn := 0.0
var _lift := 0.0:
	set(v):
		_lift = v
		queue_redraw()
var _tween: Tween


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())


func show_value(v: int) -> void:
	value = clampi(v, 1, 6)
	_named()


func _named() -> void:
	var words := I18n.t("Die: %d") % value
	if held:
		words += ", " + I18n.t("set aside")
	if marked:
		words += ", " + I18n.t("hint")
	accessibility_name = words
	queue_redraw()


## Only for the eye: the value is right at once.
func roll(v: int, seconds: float, delay: float) -> void:
	show_value(v)
	settle()
	if not is_inside_tree() or seconds <= 0.0:
		return
	var start := float((v * 5 + get_index() * 3) % ROLLING)
	_frame = start
	_lift = 1.0
	_turn = 2.4
	offset_transform_position = Vector2(-26 if get_index() % 2 == 0 else 22, 46)
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.set_parallel(true)
	_tween.tween_property(self, "_frame", start + 17.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_turn", 0.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_lift", 0.0, seconds).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_position", Vector2.ZERO, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(settle)


func settle() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	_frame = -1.0
	_turn = 0.0
	_lift = 0.0
	offset_transform_position = Vector2.ZERO
	modulate.a = 1.0


func is_rolling() -> bool:
	return _tween != null


func _draw() -> void:
	var s := minf(size.x, size.y)
	var middle := size / 2.0
	var up := s * (0.09 if held else 0.0) + _lift * s * 0.35
	var far := 1.0 + _lift * 0.5 + (0.25 if held else 0.0)
	draw_set_transform(middle + Vector2(s * 0.03, s * (0.12 + 0.05 * far)), 0.0, Vector2(1.0, 0.92))
	for i in 5:
		draw_circle(Vector2(0, s * 0.04 * far), s * (0.34 + i * 0.045 * far), Color(0, 0, 0, 0.10 / far), true, -1.0, true)
	var place := middle - Vector2(0, up)
	draw_set_transform(place, tilt if _frame < 0.0 else _turn, Vector2.ONE)
	var k := value - 1 if _frame < 0.0 else 6 + int(_frame) % ROLLING
	var box := Rect2(-s * 0.66, -s * 0.655, s * 1.32, s * 1.32)
	var shade := Color(0.56, 0.58, 0.56) if dull else Color.WHITE
	if has_focus() and is_inside_tree() and not held and not marked:
		_ring(s, P.IVORY, 2.0)
	if held or marked:
		_ring(s, P.BRASS if held else P.HINT, 4.0)
	draw_texture_rect_region(SHEET, box, Rect2(k % 6 * CELL, k / 6 * CELL, CELL, CELL), shade)
	if marked:
		draw_set_transform(place, 0.0, Vector2.ONE)
		var tip := Vector2(0, -s * 0.50)
		var arrow := PackedVector2Array([tip, tip + Vector2(-s * 0.11, -s * 0.15), tip + Vector2(s * 0.11, -s * 0.15)])
		draw_colored_polygon(arrow, P.HINT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ring(s: float, color: Color, width: float) -> void:
	var r := StyleBoxFlat.new()
	r.draw_center = false
	r.border_color = color
	r.set_border_width_all(int(width))
	r.set_corner_radius_all(int(s * 0.2))
	r.draw_center = false
	draw_style_box(r, Rect2(-s * 0.515, -s * 0.52, s * 1.03, s * 1.05))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
