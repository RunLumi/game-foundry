extends Control
# Draws one Region Digits board: the region outlines (thick where two regions meet), the digits, a dot for
# each given, an underline for each mistake, the selected square and the hinted square. Shapes carry every
# state; colour is never the only cue. The rules live in play_state.gd.

signal cell_tapped(index: int)

const PAPER := Color("f4efe4")
const INK := Color("1d2630")
const SELECT_FILL := Color("e1d5ba")
const HINT_INK := Color("2d6a8f")
const OUTER_WIDTH := 4.0
const INNER_WIDTH := 1.5
const MIN_SIDE := 240.0
const DIGIT_SCALE := 0.46

var board: Dictionary = {}
var values: Array = []
var selected: int = -1
var hint_cell: int = -1
var bad: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(MIN_SIDE, MIN_SIDE)


func show_board(b: Dictionary, vals: Array, sel: int, hint: int, bad_cells: Array) -> void:
	board = b
	values = vals
	selected = sel
	hint_cell = hint
	bad = bad_cells
	queue_redraw()


# The square under a point in this control's own coordinates, or -1 outside the board.
func cell_at(point: Vector2) -> int:
	if board.is_empty():
		return -1
	var cell := _cell_size()
	var local := point - _origin()
	if local.x < 0.0 or local.y < 0.0:
		return -1
	var x := int(local.x / cell)
	var y := int(local.y / cell)
	if x >= int(board["w"]) or y >= int(board["h"]):
		return -1
	return y * int(board["w"]) + x


func cell_rect(i: int) -> Rect2:
	var w := int(board["w"])
	var cell := _cell_size()
	var at := _origin() + Vector2(float(i % w), float(int(i / w))) * cell
	return Rect2(at, Vector2(cell, cell))


func _gui_input(event: InputEvent) -> void:
	var point := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		point = event.position
		pressed = true
	if not pressed:
		return
	var i := cell_at(point)
	if i >= 0:
		accept_event()
		cell_tapped.emit(i)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	if board.is_empty():
		return
	var w := int(board["w"])
	var h := int(board["h"])
	for i in range(w * h):
		var r := cell_rect(i)
		if i == selected:
			draw_rect(r, SELECT_FILL)
		if i == hint_cell:
			draw_rect(r.grow(-4.0), HINT_INK, false, 3.0)
	_draw_region_edges(w, h)
	_draw_digits(w, h)


func _draw_region_edges(w: int, h: int) -> void:
	var regions: Array = board["regions"]
	for i in range(w * h):
		var r := cell_rect(i)
		var x := i % w
		var y := int(i / w)
		if x + 1 < w:
			var right := r.position + Vector2(r.size.x, 0.0)
			_edge(right, right + Vector2(0.0, r.size.y), regions[i] != regions[i + 1])
		if y + 1 < h:
			var below := r.position + Vector2(0.0, r.size.y)
			_edge(below, below + Vector2(r.size.x, 0.0), regions[i] != regions[i + w])


func _edge(from: Vector2, to: Vector2, boundary: bool) -> void:
	var width := OUTER_WIDTH if boundary else INNER_WIDTH
	draw_line(from, to, INK, width)


func _draw_digits(w: int, h: int) -> void:
	var font := ThemeDB.fallback_font
	var givens: Array = board["givens"]
	var font_size := int(_cell_size() * DIGIT_SCALE)
	for i in range(w * h):
		var v := int(values[i]) if i < values.size() else 0
		if v == 0:
			continue
		var r := cell_rect(i)
		var baseline := r.position.y + r.size.y * 0.5 + font_size * 0.36
		draw_string(font, Vector2(r.position.x, baseline), str(v), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, INK)
		if int(givens[i]) != 0:
			draw_circle(r.position + Vector2(r.size.x * 0.16, r.size.y * 0.18), maxf(r.size.x * 0.045, 2.0), INK)
		if bad.has(i):
			var y := r.position.y + r.size.y * 0.83
			draw_line(Vector2(r.position.x + r.size.x * 0.28, y), Vector2(r.position.x + r.size.x * 0.72, y), INK, 3.0)


func _cell_size() -> float:
	if board.is_empty():
		return MIN_SIDE
	return minf(size.x / float(board["w"]), size.y / float(board["h"]))


func _origin() -> Vector2:
	if board.is_empty():
		return Vector2.ZERO
	var total := Vector2(float(board["w"]), float(board["h"])) * _cell_size()
	return (size - total) * 0.5
