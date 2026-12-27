extends RefCounted
## What the Golf table draws besides cards: the mown stripes under the columns with a flag in each
## cleared one, and the two ranks that fit the pile card. All of it ignores taps.

const STRIPE := Color("#1A4F3C")
const HOLE := Color("#0B2A1E")
const POLE := Color("#EEF6EF")
const PENNANT := Color("#F2B544")
const EDGE := Color("#8CC4A8")
const INK := Color("#EEF6EF")


class Flag:
	## A flag in a hole, its foot at `at`, `tall` pixels high, `up` of the way out (0 to 1).
	static func plant(ci: CanvasItem, at: Vector2, tall: float, up: float, pole: Color, pennant: Color) -> void:
		ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.38))
		ci.draw_circle(Vector2.ZERO, tall * 0.22, HOLE)
		ci.draw_set_transform(Vector2.ZERO)
		var tip := at - Vector2(0.0, tall * up)
		ci.draw_line(at, tip, pole, maxf(2.0, tall * 0.05), true)
		var drop := tall * 0.34 * up
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(tall * 0.42, drop * 0.5), tip + Vector2(0.0, drop)]), pennant)


class Green extends Control:
	const RISE_S := 0.3
	var columns: Array[Rect2] = []
	var flags: Array[bool] = []
	var up: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## cleared: per column. A column cleared since the last call raises its flag, unless still.
	func show_table(rects: Array[Rect2], cleared: Array[bool], still: bool) -> void:
		for k in cleared.size():
			if cleared[k] and not still and flags.size() == cleared.size() and not flags[k] and is_inside_tree():
				up[k] = 0.0
				create_tween().tween_method(_raise.bind(k), 0.0, 1.0, RISE_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			elif still:
				up[k] = 1.0
		columns = rects
		flags = cleared
		queue_redraw()

	func _raise(v: float, k: int) -> void:
		up[k] = v
		queue_redraw()

	func _draw() -> void:
		for k in columns.size():
			var r := columns[k]
			var box := StyleBoxFlat.new()
			box.bg_color = STRIPE
			box.set_corner_radius_all(8)
			draw_style_box(box, r)
			if flags[k]:
				var tall := minf(r.size.x * 1.15, r.size.y * 0.5)
				Flag.plant(self, Vector2(r.get_center().x - tall * 0.12, r.get_center().y + tall * 0.5), tall, up[k], POLE, PENNANT)


## Two hollow cards with the rank below and the rank above the pile card, an arrow on each. An Ace
## and a King have one neighbour, so one card.
class FitMarks extends Control:
	const GAP := 8.0
	var ranks: Array = []  # [text, +1 or -1]
	var font: Font
	var ink := INK
	var edge := EDGE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func width(card: Vector2) -> float:
		return card.x * 2.0 + GAP

	func _draw() -> void:
		var card := Vector2((size.x - GAP) / 2.0, size.y)
		for k in ranks.size():
			var r := Rect2(Vector2(k * (card.x + GAP), 0.0), card)
			var box := StyleBoxFlat.new()
			box.draw_center = false
			box.border_color = edge
			box.set_border_width_all(2)
			box.set_corner_radius_all(6)
			draw_style_box(box, r)
			var px := int(card.y * 0.4)
			var text: String = ranks[k][0]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var higher: bool = ranks[k][1] > 0
			var mid := r.position.y + card.y * (0.62 if higher else 0.38)
			draw_string(font, Vector2(r.get_center().x - w / 2.0, mid + px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
			var a := Vector2(r.get_center().x, r.position.y + card.y * (0.2 if higher else 0.8))
			var h := card.y * (0.07 if higher else -0.07)
			draw_colored_polygon(PackedVector2Array([a + Vector2(-h * 1.5, h), a + Vector2(0.0, -h), a + Vector2(h * 1.5, h)]), edge)
