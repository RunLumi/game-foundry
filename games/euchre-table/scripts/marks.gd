extends RefCounted
## Marks drawn as shapes. No bundled font has the suit symbols and Godot finds no fallback on an
## iPhone, so a suit printed as text shows nothing there (seen on the iOS simulator, 2026-12-27:
## three blank buttons where trump is named). Nothing in this game prints a suit as text.

const CardFace = preload("res://scripts/kit/card_face.gd")
const R = preload("res://scripts/rules.gd")


static func suit_shape(ci: CanvasItem, s: int, c: Vector2, size: float, col: Color) -> void:
	CardFace.draw_suit(ci, R.SUITS[s], c, size, col)


## A drawing over the whole of its parent that lets taps through.
class Layer extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## A suit in the middle of a button or a sheet row.
class Suit extends Layer:
	var suit := 0
	var ink := Color.BLACK
	var px := 24.0

	func _init(s: int, col: Color, size_px: float = 24.0) -> void:
		super()
		suit = s
		ink = col
		px = size_px

	func _draw() -> void:
		CardFace.draw_suit(self, R.SUITS[suit], size * 0.5, px, ink)


## Icons of the header and the action row; "?" explains each one.
class Icon extends Layer:
	var kind := ""  # menu, undo or hint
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


## What a side's hand came to: a tick (made it), a cross (set) or a star (euchred the callers).
class Stamp extends Control:
	var kind := ""
	var ink := Color.BLACK

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 26)

	func show_kind(k: String, spoken: String) -> void:
		kind = k
		accessibility_name = spoken
		tooltip_text = spoken
		visible = k != ""
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 12.0, ink, true, -1.0, true)
		match kind:
			"made":
				draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(6, -5)]), Color.WHITE, 3.0, true)
			"set":
				draw_line(c + Vector2(-4.5, -4.5), c + Vector2(4.5, 4.5), Color.WHITE, 3.0, true)
				draw_line(c + Vector2(4.5, -4.5), c + Vector2(-4.5, 4.5), Color.WHITE, 3.0, true)
			"euchre":
				var pts := PackedVector2Array()
				for i in 10:
					pts.append(c + Vector2(0, -8.5 if i % 2 == 0 else -3.6).rotated(TAU * i / 10.0))
				draw_colored_polygon(pts, Color.WHITE)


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
