extends Control
## One plate for each line under the town: hollow while its stops are apart, filled with a tick once
## joined. The number of squares with a track stands at the end.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Look = preload("res://scripts/fonts.gd")

var joined: Array = []
var squares := ""
var _digits: Font = Look.display()
var _figures: Font = Look.ui(600)


func show_state(new_joined: Array, new_squares: String, spoken: String) -> void:
	joined = new_joined
	squares = new_squares
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	if joined.is_empty():
		return
	var px := 18
	var words := _figures.get_string_size(squares, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var step := minf(36.0, (size.x - words - 20.0) / joined.size())
	var left := (size.x - step * joined.size() - words - 14.0) * 0.5
	for k in joined.size():
		paint(self, k, joined[k], Vector2(left + step * (k + 0.5), size.y * 0.5), step * 0.42, _digits)
	draw_string(_figures, Vector2(left + step * joined.size() + 14.0, size.y * 0.5 + px * 0.36), squares, HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.TEXT)


static func paint(on: CanvasItem, k: int, done: bool, c: Vector2, r: float, digits: Font) -> void:
	var px := int(r * 1.2)
	on.draw_circle(c, r, P.line(k), true, -1.0, true)
	if done:
		Icons.tick(on, c, r * 1.15, P.ON_LEAD)
		return
	on.draw_circle(c, r - 2.5, P.CARD, true, -1.0, true)
	var wide := digits.get_string_size(str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	on.draw_string(digits, c + Vector2(-wide * 0.5, px * 0.36), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.line(k))
