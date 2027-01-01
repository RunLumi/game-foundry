extends Button
## One plot on the parish lane: its field map drawn small, as it stands, with its own hedge and no card round it,
## and under it, on the lane, a milestone with its number. A dark stone with a tick: the road is finished. A flag
## and a frame: this map is open.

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


## The middle of the stone, which is also where the lane passes.
func stone_at() -> Vector2:
	return Vector2(size.x * 0.5, size.y - _stone_high() * 0.5 - 4.0)


func _stone_high() -> float:
	return font.get_height(number_px) + 2.0


func _draw() -> void:
	if board == null or pal.is_empty():
		return
	var hc := Display.high_contrast
	var room := Vector2(size.x - 12.0, size.y - _stone_high() - 14.0)
	var cell := floorf(minf(room.x / board.w, room.y / board.h))
	var land := Rect2(Vector2(floorf((size.x - cell * board.w) * 0.5), 5.0 + floorf(room.y - cell * board.h)), Vector2(board.w, board.h) * cell)
	var hedge: Color = pal["ink"] if hc else pal["hedge"]
	draw_rect(land.grow(2.5 if here else 1.5), hedge)
	for c in board.w * board.h:
		var col: Color = pal["plain"] if hc else pal["crop%d" % crops[board.field[c]]]
		if finished and not hc:
			col = col.lerp(pal["sun"], 0.28)
		draw_rect(Rect2(land.position + Vector2(c % board.w, c / board.w) * cell, Vector2(cell, cell)), col)
	for e in board.ne:
		var a: int = board.ends[e].x
		var c: int = board.ends[e].y
		if board.field[a] != board.field[c]:
			var from := land.position + Vector2(c % board.w, c / board.w) * cell
			draw_line(from, from + (Vector2(0, cell) if c == a + 1 else Vector2(cell, 0)), hedge, 1.5)
	_road(land, cell, hc)
	_stone(hc)
	if here:
		draw_rect(land.grow(4.5), pal["ink"], false, 2.5)
		var foot := land.position + Vector2(-4.5, -4.5)
		draw_line(foot, foot + Vector2(0, 20), pal["ink"], 2.5)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -2), foot + Vector2(15, 4), foot + Vector2(0, 11)]), pal["cart"])


func _road(land: Rect2, cell: float, hc: bool) -> void:
	if road.is_empty():
		return
	var layers: Array = [[pal["plain"], maxf(4.0, cell * 0.6)], [pal["ink"], maxf(2.5, cell * 0.4)]] if hc else [[pal["lane_edge"], maxf(3.0, cell * 0.5)], [pal["lane"], maxf(1.5, cell * 0.26)]]
	for layer in layers:
		for e in board.ne:
			if road[e]:
				var a := land.position + Vector2(board.ends[e].x % board.w + 0.5, board.ends[e].x / board.w + 0.5) * cell
				var c := land.position + Vector2(board.ends[e].y % board.w + 0.5, board.ends[e].y / board.w + 0.5) * cell
				draw_line(a, c, layer[0], layer[1], true)
				draw_circle(a, layer[1] * 0.5, layer[0], true, -1.0, true)
				draw_circle(c, layer[1] * 0.5, layer[0], true, -1.0, true)


func _stone(_hc: bool) -> void:
	var text := str(number)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px).x
	var tick := 15.0 if finished else 0.0
	var dims := Vector2(wide + tick + 12.0, _stone_high())
	var r := Rect2(stone_at() - dims * 0.5, dims)
	draw_rect(r, pal["stone_ink"] if finished else pal["stone"])
	draw_rect(r, pal["stone"] if finished else pal["stone_ink"], false, 1.5)
	var ink: Color = pal["stone"] if finished else pal["stone_ink"]
	draw_string(font, Vector2(r.position.x + 6.0 + tick, r.position.y + 1.0 + font.get_ascent(number_px)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px, ink)
	if finished:
		var at := Vector2(r.position.x + 11.0, r.get_center().y)
		draw_polyline(PackedVector2Array([at + Vector2(-5, 0), at + Vector2(-1.5, 4), at + Vector2(5, -5)]), ink, 2.4, true)
