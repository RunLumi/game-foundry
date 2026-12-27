extends RefCounted
## Marks drawn as shapes. No bundled font has the suit symbols and Godot finds no fallback on an
## iPhone, so a suit printed as text shows nothing there (seen on the iOS simulator, 2026-12-27).
## Nothing in this game prints a suit as text. Approach shared with games/euchre-table.

const CardFace = preload("res://scripts/kit/card_face.gd")


static func heart(ci: CanvasItem, c: Vector2, size: float, col: Color) -> void:
	CardFace.draw_suit(ci, "H", c, size, col)


## The queen of spades on a rose pill, `rect` high and wide.
static func queen_pill(ci: CanvasItem, rect: Rect2, f: Font, rose: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = rose
	sb.set_corner_radius_all(int(rect.size.y * 0.5))
	ci.draw_style_box(sb, rect)
	var mid := rect.get_center()
	var q := f.get_string_size("Q", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	ci.draw_string(f, Vector2(mid.x - q - 0.5, mid.y + 5.5), "Q", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	CardFace.draw_suit(ci, "S", Vector2(mid.x + 7.0, mid.y), 12.0, Color.WHITE)


## A drawing over the whole of its parent that lets taps through.
class Layer extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Icons of the header and the action row; "?" explains each one.
class Icon extends Layer:
	var kind := ""  # menu, undo, hint or last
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
		var col := ink if lit else ink.darkened(0.45)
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
			"last":  # two overlapping cards
				_card(c + Vector2(-4, -2), -0.2, col.darkened(0.35) if lit else col)
				_card(c + Vector2(4, 3), 0.16, col)

	func _card(center: Vector2, angle: float, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = col
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		draw_set_transform(center, angle, Vector2.ONE)
		draw_style_box(sb, Rect2(-9, -12, 18, 24))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
