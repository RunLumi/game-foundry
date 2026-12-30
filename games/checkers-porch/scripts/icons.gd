extends Control
## Small marks drawn as shapes (the bundled fonts have no arrows or ticks). Lets taps through.

var kind := ""  # menu or tick
var ink := Color.WHITE


func _init(k: String, col: Color) -> void:
	kind = k
	ink = col
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var c := size * 0.5
	if kind == "menu":
		for dy in [-7.0, 0.0, 7.0]:
			draw_line(c + Vector2(-10.0, dy), c + Vector2(10.0, dy), ink, 2.5, true)
	elif kind == "tick":
		var t := Vector2(16.0 if is_layout_rtl() else size.x - 16.0, 14.0)
		draw_polyline(PackedVector2Array([t + Vector2(-6, 0), t + Vector2(-2, 4), t + Vector2(6, -5)]), ink, 2.5, true)
