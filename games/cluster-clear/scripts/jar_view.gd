extends Control
## The jar: what has been taken from the tray drops in here, one small bead for each piece,
## in the order it was taken. It is the progress bar of a tray.

const Glass = preload("res://scripts/glass.gd")
const P = preload("res://scripts/palette.gd")

## Kinds of the pieces in the jar, the first taken at the bottom.
var inside: Array[int] = []
## How many pieces the tray held when it was dealt.
var room := 63


func _init() -> void:
	custom_minimum_size = Vector2(72, 88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func fill(kinds: Array[int], tray_size: int) -> void:
	inside = kinds.duplicate()
	room = maxi(tray_size, 1)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var neck := 12.0
	var body := Rect2(3, neck, w - 6, h - neck - 3)
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(1, 1, 1, 0.6)
	glass.border_color = P.DRIFT_EDGE
	glass.set_border_width_all(2)
	glass.corner_radius_top_left = 10
	glass.corner_radius_top_right = 10
	glass.corner_radius_bottom_left = 18
	glass.corner_radius_bottom_right = 18
	draw_style_box(glass, body)
	var lid := StyleBoxFlat.new()
	lid.bg_color = P.DRIFT
	lid.border_color = P.DRIFT_EDGE
	lid.set_border_width_all(2)
	lid.set_corner_radius_all(3)
	draw_style_box(lid, Rect2(w * 0.18, 2, w * 0.64, neck))
	var across := 7
	var lines := ceili(float(room) / across)
	var step := minf((body.size.x - 8) / across, (body.size.y - 8) / maxi(lines, 1))
	var left := body.position.x + (body.size.x - step * across) / 2.0
	for i in inside.size():
		var column := i % across
		var line := i / across
		var at := Vector2(left + (column + 0.5) * step, body.end.y - 4 - (line + 0.5) * step)
		draw_circle(at, step * 0.46, P.GLASS[clampi(inside[i], 0, P.GLASS.size() - 1)].darkened(0.12))
