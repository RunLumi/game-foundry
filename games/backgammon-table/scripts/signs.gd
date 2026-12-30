extends Control
## Drawn signs for the round keys (an iPhone leaves many typed symbols blank, so none is typed).
## kinds: "undo" (arrow turning back), "hint" (light bulb), "menu" (three lines).

var kind := "undo"
var ink := Color.WHITE


static func on(b: Button, sign_kind: String, color: Color) -> Control:
	var c: Control = load("res://scripts/signs.gd").new()
	c.kind = sign_kind
	c.ink = color
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(c)
	return c


func _draw() -> void:
	var o := size * 0.5
	var u := minf(size.x, size.y) / 48.0
	var dim := get_parent() is Button and (get_parent() as Button).disabled
	var col := Color(ink, 0.45) if dim else ink
	match kind:
		"undo":
			var c := o + Vector2(1, 3) * u
			draw_arc(c, 10 * u, deg_to_rad(-150), deg_to_rad(110), 28, col, 3.2 * u, true)
			var tip := c + Vector2.from_angle(deg_to_rad(-150)) * 10 * u
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, 5) * u, tip + Vector2(-3, -8) * u, tip + Vector2(7, 0) * u]), col)
		"menu":
			for y in [-8.0, 0.0, 8.0]:
				draw_line(o + Vector2(-11, y) * u, o + Vector2(11, y) * u, col, 3.0 * u, true)
		_:
			var b := o + Vector2(0, -3) * u
			for k in 5:
				var way := Vector2.from_angle(deg_to_rad(-90 + (k - 2) * 42))
				draw_line(b + way * 13 * u, b + way * 17 * u, col, 2.2 * u, true)
			draw_arc(b, 8.5 * u, deg_to_rad(125), deg_to_rad(415), 32, col, 2.6 * u, true)
			for y in [9.0, 13.0]:
				draw_line(b + Vector2(-4.5, y) * u, b + Vector2(4.5, y) * u, col, 2.4 * u, true)
