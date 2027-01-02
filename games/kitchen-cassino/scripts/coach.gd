extends Control
## The pointing finger of the first hand: it bobs over the thing to tap.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")

var bob := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bob:
		offset_transform_enabled = true
		var tween := create_tween().set_loops()
		tween.tween_property(self, "offset_transform_position", Vector2(0, -9), 0.5).set_trans(Tween.TRANS_SINE)
		tween.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_SINE)


func _draw() -> void:
	# A hand seen from the back, the forefinger pointing down.
	var w := size.x
	var h := size.y
	var pts := PackedVector2Array()
	for p in [[0.36, 0.0], [0.78, 0.0], [0.84, 0.2], [0.94, 0.34], [0.9, 0.52], [0.76, 0.5], [0.72, 0.58],
			[0.6, 0.56], [0.56, 0.62], [0.55, 0.93], [0.46, 1.0], [0.37, 0.93], [0.36, 0.52], [0.2, 0.44], [0.16, 0.3], [0.32, 0.2]]:
		pts.append(Vector2(p[0] * w, p[1] * h))
	var under := pts.duplicate()
	for i in under.size():
		under[i] += Vector2(2, 3)
	draw_colored_polygon(under, Color(0, 0, 0, 0.3))
	Paint.fill(self, pts, Tokens.PAPER)
	Paint.outline(self, pts, Tokens.INK, 2.0)
	for x in [0.6, 0.76]:
		draw_line(Vector2(x * w, 0.36 * h), Vector2(x * w, 0.54 * h), Tokens.INK, 1.4, true)
	draw_rect(Rect2(0.36 * w, 0.0, 0.43 * w, 0.09 * h), Tokens.ENAMEL_BLUE)
