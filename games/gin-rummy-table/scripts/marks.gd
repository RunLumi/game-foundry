extends RefCounted
## Marks drawn as shapes. The bundled fonts have no suit symbols, arrows or ticks and Godot finds
## no fallback for them on an iPhone, so nothing in this game prints one as text.


## A drawing over the whole of its parent that lets taps through.
class Layer extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Icons of the header, the action row and the help sheet; "?" explains each one.
class Icon extends Layer:
	var kind := ""  # menu, undo, hint, arrow or swap
	var ink := Color.WHITE
	var lit := true

	func _init(k: String, col: Color) -> void:
		super()
		kind = k
		ink = col
		custom_minimum_size = Vector2(40, 40)

	func set_lit(on: bool) -> void:
		if on != lit:
			lit = on
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := ink if lit else ink.darkened(0.5)
		match kind:
			"menu":
				for dy in [-6.0, 0.0, 6.0]:
					draw_line(c + Vector2(-9.0, dy), c + Vector2(9.0, dy), col, 2.5, true)
			"undo":  # an arrow that turns back
				draw_arc(c + Vector2(1, 1), 9.0, deg_to_rad(-150), deg_to_rad(120), 28, col, 2.5, true)
				var tip := c + Vector2(1, 1) + Vector2(9.0, 0).rotated(deg_to_rad(-150))
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-5.5, -4.0), tip + Vector2(5.5, -1.0), tip + Vector2(-2.5, 6.5)]), col)
			"hint":  # a lamp
				var top := c + Vector2(0, -3)
				draw_arc(top, 7.5, deg_to_rad(130), deg_to_rad(410), 28, col, 2.5, true)
				for dy in [6.5, 10.0]:
					draw_line(c + Vector2(-4.0, dy), c + Vector2(4.0, dy), col, 2.5, true)
				if lit:
					draw_circle(top, 2.5, col, true, -1.0, true)
			"arrow":
				_arrow(c, 11.0, 1.0, col)
			"swap":  # two arrows that change places
				_arrow(c + Vector2(0, -6), 11.0, 1.0, col)
				_arrow(c + Vector2(0, 6), 11.0, -1.0, col)

	func _arrow(c: Vector2, half: float, dir: float, col: Color) -> void:
		draw_line(c + Vector2(-half * dir, 0), c + Vector2((half - 4.0) * dir, 0), col, 2.5, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(half * dir, 0), c + Vector2((half - 7.0) * dir, -5.0), c + Vector2((half - 7.0) * dir, 5.0)]), col)


## The mark on the chosen button, drawn: the bundled fonts have no tick.
class Tick extends Layer:
	var ink := Color.BLACK

	func _init(col: Color) -> void:
		super()
		ink = col

	func _draw() -> void:
		var x := 22.0 if is_layout_rtl() else size.x - 22.0
		var c := Vector2(x, size.y / 2.0)
		draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 5), c + Vector2(8, -6)]), ink, 3.0, true)
