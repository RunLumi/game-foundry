extends Button
## One plot of the parish map: a field map drawn small, with its crops and hedges and the road as it stands.
## A tick marks a finished road; a frame marks the map that is open.

const Display = preload("res://scripts/kit/display.gd")
const Rules = preload("res://scripts/rules.gd")

var board: Rules = null
var crops := PackedInt32Array()
var road: Array = []  # true per stretch; empty when nothing is laid
var finished := false
var here := false
var number := 0
var pal: Dictionary = {}
var font: Font
var number_px := 16


func _draw() -> void:
	if board == null or pal.is_empty():
		return
	var hc := Display.high_contrast
	var label := font.get_height(number_px) + 2.0
	var room := Vector2(size.x - 10.0, size.y - label - 8.0)
	var cell := floorf(minf(room.x / board.w, room.y / board.h))
	var origin := Vector2(floorf((size.x - cell * board.w) * 0.5), 5.0 + floorf((room.y - cell * board.h) * 0.5))
	var hedge: Color = pal["ink"] if hc else pal["hedge"]
	draw_rect(Rect2(origin - Vector2(1.5, 1.5), Vector2(board.w, board.h) * cell + Vector2(3, 3)), hedge)
	for c in board.w * board.h:
		var col: Color = pal["plain"] if hc else pal["crop%d" % crops[board.field[c]]]
		if finished and not hc:
			col = col.lerp(pal["sun"], 0.28)
		draw_rect(Rect2(origin + Vector2(c % board.w, c / board.w) * cell, Vector2(cell, cell)), col)
	for e in board.ne:
		var a: int = board.ends[e].x
		var c: int = board.ends[e].y
		if board.field[a] != board.field[c]:
			var from := origin + Vector2(c % board.w, c / board.w) * cell
			draw_line(from, from + (Vector2(0, cell) if c == a + 1 else Vector2(cell, 0)), hedge, 1.5)
	if not road.is_empty():
		var layers: Array = [[pal["plain"], maxf(4.0, cell * 0.6)], [pal["ink"], maxf(2.5, cell * 0.4)]] if hc else [[pal["lane_edge"], maxf(3.0, cell * 0.5)], [pal["lane"], maxf(1.5, cell * 0.26)]]
		for pass_ in layers:
			for e in board.ne:
				if road[e]:
					var a := origin + Vector2(board.ends[e].x % board.w + 0.5, board.ends[e].x / board.w + 0.5) * cell
					var c := origin + Vector2(board.ends[e].y % board.w + 0.5, board.ends[e].y / board.w + 0.5) * cell
					draw_line(a, c, pass_[0], pass_[1], true)
					draw_circle(a, pass_[1] * 0.5, pass_[0], true, -1.0, true)
					draw_circle(c, pass_[1] * 0.5, pass_[0], true, -1.0, true)
	var text := str(number)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px).x
	var base := size.y - 4.0 - font.get_descent(number_px)
	draw_string(font, Vector2((size.x - wide) * 0.5 - (7.0 if finished else 0.0), base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px, pal["ink"])
	if finished:
		var at := Vector2((size.x + wide) * 0.5 + 3.0, base - number_px * 0.34)
		draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 4), at + Vector2(6, -5)]), pal["ink"], 2.4, true)
	if here:
		draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), pal["ink"], false, 3.0)
