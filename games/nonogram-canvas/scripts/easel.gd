extends Control
## The canvas on the easel: squares with their numbers on the left and above, a small view of the whole
## picture in the corner between them, and close up a window on part of it. When the picture is done the
## colors run in from the last square and the canvas grows into its frame. Shows a state and tells where the
## finger is; changes nothing in the game. An invisible button on each square serves keyboard and screen reader.

const P = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const Look = preload("res://scripts/fonts.gd")

signal pressed_at(cell: int)
signal moved_to(cell: int)
signal released
signal rested  # the finished picture hangs in its frame

const EDGE := 8.0  # canvas around squares and numbers
const TOUCH := 42.0  # the least side of a square close up: 44 points on a phone 390 wide or more
const MOST_CELL := 70.0
const FLOOD_S := 0.055  # seconds for the colors to run one square further
const HANG_S := 0.55
const FRAME := 13.0
const EDGE_STEP_S := 0.16  # close up: how fast the window follows a finger at its edge
const COACH_S := 2.4

var board: Dictionary = {}
var state: Array = []
var cells: Array[Button] = []
var solved := false
var still := false  # reduced motion
var close_up := false
var plain := false  # a small drawing in the "?" sheet: no shadow, no corner view
var hint_cells: Array = []
var hint_value := 0  # Rules.PAINT, Rules.MARK or 0 for squares that are wrong
var hint_line := Vector2i(-1, 0)  # row or column, and 1 for a column
var at_cell := -1  # the square the finger or the keyboard is on
var coach_row := -1  # a pointer paints along this row
var window := Vector2i.ZERO  # first column and row shown close up

var _seen: Array = []
var _shown := Vector2i.ONE  # columns and rows shown
var _cell := 30.0
var _grid := Vector2.ZERO
var _gutter := Vector2.ZERO
var _px := 17
var _numbers: Font = Look.numbers()
var _finger := Vector2.INF
var _holding := ""  # "", "paint" or "view"
var _edge_wait := 0.0
var _flood := INF
var _flood_from := 0
var _beat := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(measure)
	set_process(false)


func open(new_board: Dictionary, new_state: Array, done: bool) -> void:
	board = new_board
	solved = done
	_flood = INF
	_holding = ""
	_finger = Vector2.INF
	at_cell = -1
	window = Vector2i.ZERO
	for b in cells:
		remove_child(b)
		b.queue_free()
	cells.clear()
	for c in int(board["n"]) * int(board["n"]):
		cells.append(_square_button(c))
	show_state(new_state)
	measure()


func _square_button(c: int) -> Button:
	var b := Button.new()
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	var ring := StyleBoxFlat.new()
	ring.bg_color = P.CLEAR
	ring.border_color = P.POINT
	ring.set_border_width_all(3)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(func() -> void:
		pressed_at.emit(c)
		released.emit())
	b.focus_entered.connect(func() -> void:
		at_cell = c
		_bring_in(c)
		queue_redraw())
	add_child(b)
	return b


func show_state(new_state: Array) -> void:
	state = new_state
	_seen = Rules.understood(board, state)
	queue_redraw()


## The picture is done: colors run in from `from`.
func finish(from: int) -> void:
	solved = true
	_holding = ""
	hint_cells = []
	hint_line = Vector2i(-1, 0)
	_flood_from = from
	_flood = INF if still else 0.0
	measure()
	set_process(not still)
	if still:
		rested.emit()


func set_close_up(on: bool) -> void:
	close_up = on
	measure()
	if on and at_cell >= 0:
		_bring_in(at_cell)


func rest() -> void:
	_holding = ""
	_finger = Vector2.INF
	queue_redraw()


# ── size and place ──────────────────────────────────────────────────────────
## Close-up is worth a key only where the whole canvas has small squares.
func has_close_up() -> bool:
	return not board.is_empty() and not solved and _whole_cell() < TOUCH


func _number_px(cell: float) -> int:
	return clampi(int(cell * 0.62), 16, 24) if not Display.large_text else clampi(int(cell * 0.7), 19, 28)


func _gutters(px: int) -> Vector2:
	var wide := 0.0
	var high := 0
	for numbers in board["rows"]:
		wide = maxf(wide, _row_width(numbers, px))
	for numbers in board["cols"]:
		high = maxi(high, maxi(1, numbers.size()))
	return Vector2(wide + 8.0, high * roundf(px * 1.12) + 6.0)


func _gap(px: int) -> float:
	return roundf(px * 0.36)


func _row_width(numbers: Array, px: int) -> float:
	var wide := 0.0
	for v in numbers if not numbers.is_empty() else [0]:
		wide += _numbers.get_string_size(str(v), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + _gap(px)
	return wide


func _whole_cell() -> float:
	var n: int = board["n"]
	var gutter := _gutters(_number_px(1.0))
	return minf((size.x - EDGE * 2.0 - gutter.x) / n, (size.y - EDGE * 2.0 - gutter.y) / n)


func measure() -> void:
	if board.is_empty() or size.x < 20.0:
		return
	var n: int = board["n"]
	_shown = Vector2i(n, n)
	_px = _number_px(1.0)
	_cell = minf(_whole_cell(), MOST_CELL)
	if close_up and has_close_up():
		_gutter = _gutters(_px).max(Vector2(60, 60))
		var room := size - Vector2.ONE * EDGE * 2.0 - _gutter
		_shown = Vector2i(clampi(int(room.x / TOUCH), 1, n), clampi(int(room.y / TOUCH), 1, n))
		_cell = minf(minf(room.x / _shown.x, room.y / _shown.y), MOST_CELL)
		_shown.y = clampi(int(room.y / _cell), 1, n)
	else:
		for px in range(_number_px(_cell), _px - 1, -1):  # larger numbers where they cost no square
			var gutter := _gutters(px)
			var cell := minf(minf((size.x - EDGE * 2.0 - gutter.x) / n, (size.y - EDGE * 2.0 - gutter.y) / n), MOST_CELL)
			if cell >= _cell * 0.93 or px == _px:
				_px = px
				_gutter = gutter
				_cell = cell
				break
	_cell = floorf(_cell * 2.0) * 0.5
	window = window.clamp(Vector2i.ZERO, Vector2i(n, n) - _shown)
	var whole := _gutter + Vector2(_shown) * _cell
	_grid = ((size - whole) * 0.5).floor() + _gutter
	_place_buttons()
	queue_redraw()


func _place_buttons() -> void:
	var n: int = board["n"]
	for c in cells.size():
		var at := Vector2i(c % n, c / n) - window
		cells[c].position = _grid + Vector2(at) * _cell
		cells[c].size = Vector2(_cell, _cell)
		cells[c].visible = Rect2i(Vector2i.ZERO, _shown).grow(1).has_point(at)  # one more, so that arrow keys go on
		cells[c].modulate.a = 1.0 if Rect2i(Vector2i.ZERO, _shown).has_point(at) else 0.0


func _bring_in(cell: int) -> void:
	var at := Vector2i(cell % int(board["n"]), cell / int(board["n"]))
	_look_at(Vector2i(clampi(window.x, at.x - _shown.x + 1, at.x), clampi(window.y, at.y - _shown.y + 1, at.y)))


func _look_at(corner: Vector2i) -> void:
	var to := corner.clamp(Vector2i.ZERO, Vector2i(board["n"], board["n"]) - _shown)
	if to != window:
		window = to
		_place_buttons()
		queue_redraw()


func is_windowed() -> bool:
	return _shown.x < int(board.get("n", 0)) or _shown.y < int(board.get("n", 0))


## The corner between the numbers, where the whole picture is seen small.
func corner_view() -> Rect2:
	var side := minf(_gutter.x, _gutter.y) - 8.0
	return Rect2(_grid - Vector2(side + 7.0, side + 7.0), Vector2(side, side))


func square(cell: int) -> Rect2:
	var n: int = board["n"]
	return Rect2(_grid + Vector2(Vector2i(cell % n, cell / n) - window) * _cell, Vector2(_cell, _cell))


## The height the canvas would like at a width.
func height_for(width: float, room: float) -> float:
	return minf(room, width + 110.0)


# ── finger ──────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if board.is_empty() or plain:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position)
		elif _holding != "":
			var was := _holding
			_holding = ""
			_finger = Vector2.INF
			if was == "paint":
				released.emit()
			queue_redraw()
	elif event is InputEventMouseMotion and _holding != "":
		_finger = event.position
		if _holding == "view":
			_move_view()
		else:
			_follow()


func _press(at: Vector2) -> void:
	_finger = at
	if is_windowed() and corner_view().grow(8.0).has_point(at):
		_holding = "view"
		_move_view()
	elif not solved and Rect2(_grid, Vector2(_shown) * _cell).grow(4.0).has_point(at):
		_holding = "paint"
		at_cell = _under(at)
		pressed_at.emit(at_cell)
		_edge_wait = 0.0
		set_process(true)
		queue_redraw()


func _under(at: Vector2) -> int:
	var spot := Vector2i(((at - _grid) / _cell).floor()).clamp(Vector2i.ZERO, _shown - Vector2i.ONE) + window
	return spot.y * int(board["n"]) + spot.x


func _follow() -> void:
	var cell := _under(_finger)
	if cell != at_cell:
		at_cell = cell
		moved_to.emit(cell)
		queue_redraw()


func _move_view() -> void:
	var view := corner_view()
	var share := (_finger - view.position) / view.size * float(board["n"])
	_look_at(Vector2i((share - Vector2(_shown) * 0.5).round()))


func _process(delta: float) -> void:
	var busy := false
	if _holding == "paint" and is_windowed():
		busy = true
		_edge_wait += delta
		var beyond := Vector2i.ZERO
		var area := Rect2(_grid, Vector2(_shown) * _cell)
		for axis in 2:
			if _finger[axis] < area.position[axis]:
				beyond[axis] = -1
			elif _finger[axis] > area.end[axis]:
				beyond[axis] = 1
		if beyond != Vector2i.ZERO and _edge_wait > EDGE_STEP_S:
			_edge_wait = 0.0
			_look_at(window + beyond)
			_follow()
	if _flood < INF:
		_flood += delta
		busy = true
		if _flood > _flood_length() + HANG_S:
			_flood = INF
			rested.emit()
		queue_redraw()
	if coach_row >= 0 and not still:
		_beat += delta
		busy = true
		queue_redraw()
	set_process(busy)


func set_coach(row: int) -> void:
	if row != coach_row:
		coach_row = row
		_beat = 0.0
		queue_redraw()
	if row >= 0 and not still:
		set_process(true)


func _flood_length() -> float:
	return float(board["n"]) * 1.45 * FLOOD_S


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if board.is_empty():
		return
	if solved:
		var hang := 1.0 if _flood == INF else clampf((_flood - _flood_length()) / HANG_S, 0.0, 1.0)
		hang = hang * hang * (3.0 - 2.0 * hang)
		if hang > 0.0:
			_draw_hung(hang)
			return
	_draw_canvas()
	_draw_band()
	_draw_numbers()
	_draw_squares()
	_draw_lines()
	_draw_hint()
	_draw_corner()
	_draw_pointer()


func _draw_canvas() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = P.CANVAS
	sheet.set_corner_radius_all(5)
	if not plain:
		sheet.shadow_color = Color(0, 0, 0, 0.35)
		sheet.shadow_size = 9
		sheet.shadow_offset = Vector2(0, 4)
	draw_style_box(sheet, Rect2(_grid - _gutter, _gutter + Vector2(_shown) * _cell).grow(EDGE))


## The row and the column one is working on.
func _draw_band() -> void:
	if at_cell < 0 or _holding != "paint":
		return
	var at := Vector2i(at_cell % int(board["n"]), at_cell / int(board["n"])) - window
	draw_rect(Rect2(_grid.x - _gutter.x, _grid.y + at.y * _cell, _gutter.x + _shown.x * _cell, _cell), P.BAND)
	draw_rect(Rect2(_grid.x + at.x * _cell, _grid.y - _gutter.y, _cell, _gutter.y + _shown.y * _cell), P.BAND)


func _draw_numbers() -> void:
	var n: int = board["n"]
	var high := roundf(_px * 1.12)
	for i in _shown.y:
		var k := i + window.y
		var numbers: Array = board["rows"][k]
		var done := Rules.ticked(numbers, Rules.line(_seen, k, false, n))
		var x := _grid.x - 4.0
		for j in range(maxi(1, numbers.size()) - 1, -1, -1):
			var text := str(numbers[j]) if not numbers.is_empty() else "0"
			x -= _numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x
			_number(Vector2(x, _grid.y + (i + 0.5) * _cell), text, numbers.is_empty() or done[j])
			x -= _gap(_px)
	for i in _shown.x:
		var k := i + window.x
		var numbers: Array = board["cols"][k]
		var done := Rules.ticked(numbers, Rules.line(_seen, k, true, n))
		for j in maxi(1, numbers.size()):
			var text := str(numbers[numbers.size() - 1 - j]) if not numbers.is_empty() else "0"
			var wide := _numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x
			_number(Vector2(_grid.x + (i + 0.5) * _cell - wide * 0.5, _grid.y - 3.0 - (j + 0.5) * high), text,
				numbers.is_empty() or done[numbers.size() - 1 - j])


## A number that is ticked off is paler and underlined.
func _number(left: Vector2, text: String, done: bool) -> void:
	var wide := _numbers.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x
	draw_string(_numbers, left + Vector2(0, _px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, P.TICKED if done else P.INK)
	if done:
		draw_line(left + Vector2(0, _px * 0.46), left + Vector2(wide, _px * 0.46), P.TICKED, 1.5)


func _draw_squares() -> void:
	var n: int = board["n"]
	for y in range(window.y, window.y + _shown.y):
		for x in range(window.x, window.x + _shown.x):
			var c := y * n + x
			var box := square(c)
			if solved and _flood / FLOOD_S >= Vector2(x - _flood_from % n, y - _flood_from / n).length():
				draw_rect(box, board["paint"][c])
			elif state[c] == Rules.PAINT:
				Signs.dab(self, box, c, P.DAB if not Display.high_contrast else P.INK)
			elif state[c] == Rules.MARK:
				Signs.note(self, box.get_center(), _cell)
			elif _seen[c] == Rules.MARK and not solved:
				Signs.note(self, box.get_center(), _cell, true)


func _draw_lines() -> void:
	var n: int = board["n"]
	var area := Vector2(_shown) * _cell
	for strong in [false, true]:
		for axis in 2:
			for i in _shown[axis] + 1:
				var k: int = i + window[axis]
				if (k % 5 == 0 or k == n) != strong:
					continue
				var ink := (P.RULE if not Display.high_contrast else P.INK) if strong else (P.WEAVE if not Display.high_contrast else P.RULE)
				var from := _grid + (Vector2(i * _cell, 0) if axis == 0 else Vector2(0, i * _cell))
				draw_line(from, from + (Vector2(0, area.y) if axis == 0 else Vector2(area.x, 0)), ink, 2.0 if strong else 1.0)


func _draw_hint() -> void:
	if hint_line.x >= 0:
		var k := hint_line.x - window[0 if hint_line.y == 1 else 1]
		var long := Rect2(_grid.x - _gutter.x, _grid.y + k * _cell, _gutter.x + _shown.x * _cell, _cell) if hint_line.y == 0 \
			else Rect2(_grid.x + k * _cell, _grid.y - _gutter.y, _cell, _gutter.y + _shown.y * _cell)
		draw_rect(long.grow(1.0), P.POINT, false, 2.5)
	for c in hint_cells:
		var box := square(c)
		if not Rect2(_grid, Vector2(_shown) * _cell).grow(1.0).encloses(box):
			continue
		match hint_value:
			Rules.PAINT:
				draw_rect(box.grow(-_cell * 0.16), Color(P.POINT, 0.28))
				draw_rect(box.grow(-_cell * 0.16), P.POINT, false, 2.0)
			Rules.MARK:
				Signs.note(self, box.get_center(), _cell, false, P.POINT)
			_:
				draw_arc(box.get_center(), _cell * 0.43, 0.0, TAU, 32, P.CANVAS, maxf(5.0, _cell * 0.2), true)
				draw_arc(box.get_center(), _cell * 0.43, 0.0, TAU, 32, P.WARN, maxf(2.5, _cell * 0.1), true)


## The whole picture, small; close up also the part one is looking at. Drag it to look elsewhere.
func _draw_corner() -> void:
	var view := corner_view()
	if plain or view.size.x < 26.0:
		return
	var n: int = board["n"]
	var dot := view.size.x / n
	draw_rect(view, P.PAPER_CARD)
	for c in n * n:
		if state[c] == Rules.PAINT:
			draw_rect(Rect2(view.position + Vector2(c % n, c / n) * dot, Vector2(dot, dot)), P.DAB)
	draw_rect(view, P.RULE, false, 1.0)
	if is_windowed():
		draw_rect(Rect2(view.position + Vector2(window) * dot, Vector2(_shown) * dot), P.POINT, false, 3.0)


## The finished picture on its way into the frame, and in it.
func _draw_hung(hang: float) -> void:
	var n: int = board["n"]
	var side := floorf(minf(size.x, size.y) - FRAME * 2.0 - 8.0)
	var end := Rect2(((size - Vector2(side, side)) * 0.5).floor(), Vector2(side, side))
	var from := Rect2(_grid, Vector2(n, n) * _cell)
	var place := Rect2(from.position.lerp(end.position, hang), from.size.lerp(end.size, hang))
	var shade := StyleBoxFlat.new()
	shade.bg_color = P.WOOD_DARK
	shade.shadow_color = Color(0, 0, 0, 0.4 * hang)
	shade.shadow_size = 12
	shade.shadow_offset = Vector2(0, 6)
	frame(self, place, FRAME * hang, shade)
	draw_texture_rect(_painting(), place, false)
	_draw_strokes(place)


static func frame(on: CanvasItem, picture: Rect2, width: float, under: StyleBox = null) -> void:
	if width < 1.0:
		return
	if under != null:
		on.draw_style_box(under, picture.grow(width))
	on.draw_rect(picture.grow(width), P.WOOD_DARK)
	on.draw_rect(picture.grow(width - 1.5), P.WOOD)
	on.draw_rect(Rect2(picture.position - Vector2.ONE * (width - 1.5), Vector2(picture.size.x + (width - 1.5) * 2.0, width * 0.36)), P.WOOD_LIGHT)
	on.draw_rect(picture.grow(width * 0.3), P.WOOD_DARK)
	on.draw_rect(picture.grow(width * 0.3 - 1.5), P.WOOD_LIGHT)


var _texture: ImageTexture


func _painting() -> ImageTexture:
	if _texture == null or _texture.get_meta("of") != board.hash():
		var n: int = board["n"]
		var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for c in n * n:
			image.set_pixel(c % n, c / n, board["paint"][c])
		_texture = ImageTexture.create_from_image(image)
		_texture.set_meta("of", board.hash())
	return _texture


## Brush marks over the finished colors, so a square looks painted and not printed.
func _draw_strokes(place: Rect2) -> void:
	var n: int = board["n"]
	var u := place.size.x / n
	if u < 9.0:
		return
	for c in n * n:
		var ink: Color = board["paint"][c]
		var at := place.position + Vector2(c % n, c / n) * u
		for stripe in 2:
			var y := at.y + u * (0.24 + 0.4 * stripe + 0.06 * ((c * 5 + stripe) % 3))
			draw_line(Vector2(at.x + u * 0.1 * (1 + (c + stripe) % 3), y), Vector2(at.x + u * (0.94 - 0.1 * ((c * 3 + stripe) % 3)), y),
				Color(ink.lightened(0.35) if stripe == 0 else ink.darkened(0.3), 0.28), maxf(1.0, u * 0.08), true)


## On the very first board a fingertip shows how to paint along a row.
func _draw_pointer() -> void:
	if coach_row < 0 or solved:
		return
	var n: int = board["n"]
	var share := 0.5 if still else clampf(fmod(_beat, COACH_S) / (COACH_S * 0.7), 0.0, 1.0)
	share = share * share * (3.0 - 2.0 * share)
	var from := square(coach_row * n).get_center()
	var to := square(coach_row * n + n - 1).get_center()
	var at := from.lerp(to, share)
	draw_line(from, at, Color(P.POINT, 0.35), _cell * 0.5, true)
	draw_circle(at, _cell * 0.26, P.PAPER_CARD, true, -1.0, true)
	draw_arc(at, _cell * 0.26, 0.0, TAU, 36, P.POINT, 3.0, true)
