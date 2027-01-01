extends Button
## A small plan of the finished board, always on the page: the picture, or the way the numbers run
## from 1 (a dot) to the gap (an empty corner). Pressing it shows the plan large.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")

var n := 3
var goal: Array = []
var picture: Texture2D  # null when the tiles show numbers only


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	focus_mode = Control.FOCUS_ALL
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(item, StyleBoxEmpty.new())
	var ring := Keys.box(P.CLEAR, P.INK, 3, 10)
	ring.set_expand_margin_all(3.0)
	add_theme_stylebox_override("focus", ring)


func show_plan(new_n: int, new_goal: Array, new_picture: Texture2D) -> void:
	n = new_n
	goal = new_goal
	picture = new_picture
	queue_redraw()


func _draw() -> void:
	if goal.is_empty():
		return
	var side := minf(size.x, size.y)
	var all := Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	draw_style_box(Keys.box(P.WALNUT, P.WALNUT_LIGHT, 1, 7), all)
	var inner := all.grow(-5.0)
	if picture != null:
		draw_texture_rect(picture, inner, false)
		return
	draw_rect(inner, P.MAPLE)
	var p := inner.size.x / n
	for i in range(1, n):
		draw_line(inner.position + Vector2(i * p, 0), inner.position + Vector2(i * p, inner.size.y), Color(P.TILE_INK, 0.22), 1.0)
		draw_line(inner.position + Vector2(0, i * p), inner.position + Vector2(inner.size.x, i * p), Color(P.TILE_INK, 0.22), 1.0)
	draw_rect(Rect2(inner.end - Vector2(p, p), Vector2(p, p)), P.WELL)
	var way := PackedVector2Array()
	for value in range(1, n * n):
		var cell := goal.find(value)
		way.append(inner.position + Vector2(cell % n + 0.5, cell / n + 0.5) * p)
	# Steps between neighbors are solid; a jump to the next line is thin.
	for i in way.size() - 1:
		var near := way[i].distance_to(way[i + 1]) < p * 1.1
		draw_line(way[i], way[i + 1], P.TILE_INK if near else Color(P.TILE_INK, 0.35), 2.4 if near else 1.0, true)
	draw_circle(way[0], maxf(3.0, p * 0.22), P.TILE_INK, true, -1.0, true)
