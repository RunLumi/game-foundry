extends Control
## The tray on screen. It shows what flow gives it and says which cell was tapped; it knows
## nothing about scores or saving.

signal tapped(cell: Vector2i)

const Rules = preload("res://scripts/rules.gd")
const Glass = preload("res://scripts/glass.gd")
const P = preload("res://scripts/palette.gd")

const FALL_S := 0.2
const FRAME := 8.0

var board: Array = []
var columns := 7
var rows := 9
var chosen: Array[Vector2i] = []
var shown_way: Array[Vector2i] = []
var cursor := Vector2i(-1, -1)
var reduce_motion := false

var _from := {}          # new cell -> the place it falls from, in cells
var _fall := 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	# Columns are columns in every language: never mirrored.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)


func show_tray(tray: Array, width: int, height: int) -> void:
	board = Rules.copy(tray)
	columns = maxi(width, 1)
	rows = maxi(height, 1)
	chosen = []
	shown_way = []
	_from = {}
	_fall = 1.0
	set_process(false)
	queue_redraw()


## Shows `tray`, which is the tray before without `gone`, with the pieces sliding into place.
func let_fall(before: Array, gone: Array, tray: Array) -> void:
	board = Rules.copy(tray)
	chosen = []
	shown_way = []
	_from = {}
	var lost := {}
	for cell in gone:
		lost[cell] = true
	var to_column := 0
	for x in before.size():
		var height := 0
		for y in (before[x] as Array).size():
			if lost.has(Vector2i(x, y)):
				continue
			var now := Vector2i(to_column, height)
			if now != Vector2i(x, y):
				_from[now] = Vector2(x, y)
			height += 1
		if height > 0:
			to_column += 1
	_fall = 1.0 if reduce_motion else 0.0
	set_process(_fall < 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	_fall = minf(1.0, _fall + delta / FALL_S)
	if _fall >= 1.0:
		_from = {}
		set_process(false)
	queue_redraw()


## The side of one cell, in points.
func cell_side() -> float:
	return floorf(minf((size.x - FRAME * 2) / columns, (size.y - FRAME * 2) / rows))


## The slate the cells lie on, centred in this control.
func bed() -> Rect2:
	var side := cell_side()
	var s := Vector2(side * columns, side * rows)
	return Rect2(((size - s) / 2.0).floor(), s)


## The middle of a cell (a cell may be fractional while it falls).
func center_of(cell: Vector2) -> Vector2:
	var area := bed()
	var side := cell_side()
	return Vector2(area.position.x + (cell.x + 0.5) * side, area.end.y - (cell.y + 0.5) * side)


func cell_at(point: Vector2) -> Vector2i:
	var area := bed()
	var side := cell_side()
	if side <= 0.0 or not area.has_point(point):
		return Vector2i(-1, -1)
	return Vector2i(int((point.x - area.position.x) / side), int((area.end.y - point.y) / side))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var cell := cell_at(event.position)
		if cell.x >= 0:
			cursor = Vector2i(-1, -1)
			accept_event()
			tapped.emit(cell)
		return
	var step := Vector2i.ZERO
	if event.is_action_pressed("ui_left"):
		step = Vector2i(-1, 0)
	elif event.is_action_pressed("ui_right"):
		step = Vector2i(1, 0)
	elif event.is_action_pressed("ui_up"):
		step = Vector2i(0, 1)
	elif event.is_action_pressed("ui_down"):
		step = Vector2i(0, -1)
	elif event.is_action_pressed("ui_accept"):
		if cursor.x >= 0:
			accept_event()
			tapped.emit(cursor)
		return
	if step == Vector2i.ZERO:
		return
	if cursor.x < 0:
		cursor = Vector2i(0, 0)
	else:
		var next := (cursor + step).clamp(Vector2i.ZERO, Vector2i(columns - 1, rows - 1))
		if next == cursor:
			return  # let focus leave the tray at its edge
		cursor = next
	accept_event()
	queue_redraw()


func _draw() -> void:
	var side := cell_side()
	if side <= 0.0:
		return
	var area := bed()
	var frame := StyleBoxFlat.new()
	frame.bg_color = P.BED
	frame.border_color = P.DRIFT
	frame.set_border_width_all(int(FRAME))
	frame.set_corner_radius_all(14)
	frame.shadow_color = Color(0, 0, 0, 0.18)
	frame.shadow_size = 6
	frame.shadow_offset = Vector2(0, 3)
	draw_style_box(frame, area.grow(FRAME))
	for x in columns:
		for y in rows:
			draw_circle(center_of(Vector2(x, y)), 2.0, P.BED_MARK)
	var lit := {}
	for cell in chosen:
		lit[cell] = true
	var shown := {}
	for cell in shown_way:
		shown[cell] = true
	var alone := Rules.alone(board)
	for x in board.size():
		for y in (board[x] as Array).size():
			var cell := Vector2i(x, y)
			var at := center_of(Vector2(cell))
			if _from.has(cell):
				var eased := _fall * _fall * (3.0 - 2.0 * _fall)
				at = center_of(_from[cell]).lerp(at, eased)
			var kind := int(board[x][y])
			var r := side * 0.46
			if lit.has(cell):
				draw_circle(at, side * 0.5, P.SUN)
				at += Vector2(0, -2)
				r = side * 0.43
			Glass.draw_piece(self, at, r, kind, x * 7 + y * 3 + kind)
			if shown.has(cell) and not lit.has(cell):
				draw_arc(at, side * 0.47, 0.0, TAU, 32, P.SUN, 4.0, true)
			if alone.has(kind):
				# The last of its kind: a dashed ring.
				for i in 8:
					draw_arc(at, side * 0.47, TAU * i / 8.0, TAU * (i + 0.55) / 8.0, 6, P.FOAM, 3.0, true)
			if has_focus() and cursor == cell:
				draw_rect(Rect2(center_of(Vector2(cell)) - Vector2(side, side) / 2, Vector2(side, side)), P.FOAM, false, 3.0)
	if has_focus() and cursor.x >= 0 and Rules.kind_at(board, cursor) < 0:
		draw_rect(Rect2(center_of(Vector2(cursor)) - Vector2(side, side) / 2, Vector2(side, side)), P.FOAM, false, 3.0)
