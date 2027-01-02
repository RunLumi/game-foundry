extends Control
## Small drawn signs for keys; an iPhone leaves many typed symbols blank, so none is typed.
## kind: "bulb" (hint), "undo" (arrow turning back).

var kind := "bulb"
var ink := Color.WHITE


static func on(b: Control, sign_kind: String, color: Color) -> Control:
	var c: Control = load("res://scripts/signs.gd").new()
	c.kind = sign_kind
	c.ink = color
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(c)
	return c


func _draw() -> void:
	var c := size / 2.0
	var s := minf(minf(size.x, size.y), 56.0)
	if kind == "undo":
		draw_arc(c + Vector2(0, s * 0.04), s * 0.2, -PI * 0.75, PI * 0.65, 24, ink, 3.0, true)
		var tip := c + Vector2(0, s * 0.04) + Vector2.from_angle(-PI * 0.75) * s * 0.2
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.13, s * 0.05), tip + Vector2(s * 0.09, s * 0.09), tip + Vector2(-s * 0.02, -s * 0.14)]), ink)
		return
	var top := c - Vector2(0, s * 0.07)
	draw_arc(top, s * 0.17, PI * 0.72, PI * 2.28, 28, ink, 2.6, true)
	for side in [-1.0, 1.0]:
		draw_line(top + Vector2.from_angle(PI / 2.0 + side * PI * 0.22) * s * 0.17, c + Vector2(-side * s * 0.065, s * 0.15), ink, 2.6, true)
	for k in 2:
		draw_line(c + Vector2(-s * 0.065, s * (0.16 + k * 0.06)), c + Vector2(s * 0.065, s * (0.16 + k * 0.06)), ink, 2.4, true)
