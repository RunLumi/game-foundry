extends Control
## The board: a colored star chart, drawn in one piece, with one invisible button per square on top
## (touch, keyboard and screen reader). A tap changes one square; a finger drawn across squares
## crosses them out. When the board is solved, night falls: the washes go dark, the crowns turn into
## stars and a line joins them. Shows a state; changes nothing in the game.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Rules = preload("res://scripts/rules.gd")
const Tints = preload("res://scripts/tints.gd")
const Display = preload("res://scripts/display.gd")
const Constellation = preload("res://scripts/constellation.gd")

signal tapped(index: int)
signal stroke_started(index: int)
signal stroked(index: int)
signal stroke_ended

const MIN_SIDE := 44.0
const SMALL_SIDE := 39.0  # nine squares on the narrowest phone
const MAX_SIDE := 84.0
const POP_S := 0.2
const NIGHT_S := 0.7
const LINE_S := 0.09  # the line needs this long from star to star

var level: Dictionary = {}
var entries: Array = []
var cells: Array[Button] = []
var still := false  # reduced motion: every change is shown at once
var solved := false
var auto_cross := false  # small crosses on every square a queen rules out
var small := false  # a picture in the "?" sheet
var hint_cells: Array = []
var hint_area: Array = []
var coach_cell := -1

var _side := 48.0
var _origin := Vector2.ZERO
var _washes: Array = []
var _out: Dictionary = {}
var _clashes: Array = []
var _pop: PackedFloat32Array = []
var _night := 0.0
var _line := 0.0
var _time := 0.0
var _pressed_on := -1
var _stroking := false
var _last := -1


func _init() -> void:
	resized.connect(_place)
	layout_direction = Control.LAYOUT_DIRECTION_LTR


static func least_side(n: int) -> float:
	return MIN_SIDE if n < 9 else SMALL_SIDE


## Opens a board: new buttons, everything at rest.
func open(new_level: Dictionary, new_entries: Array) -> void:
	level = new_level
	_washes = Tints.washes(level)
	for old in cells:
		remove_child(old)
		old.queue_free()
	cells = []
	_end_stroke()
	var n := Rules.side(level)
	custom_minimum_size.y = least_side(n) * n
	for i in n * n:
		var cell := Button.new()
		cell.name = "Square%d" % i
		cell.focus_mode = Control.FOCUS_ALL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS  # the plate follows the finger from square to square
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			cell.add_theme_stylebox_override(item, StyleBoxEmpty.new())
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.INK
		ring.set_border_width_all(4)
		ring.set_corner_radius_all(6)
		cell.add_theme_stylebox_override("focus", ring)
		cell.pressed.connect(_on_pressed.bind(i))
		add_child(cell)
		cells.append(cell)
	_pop.resize(n * n)
	show_entries(new_entries)
	_settle()
	_place()


func _on_pressed(index: int) -> void:
	if not _stroking:
		tapped.emit(index)


func show_entries(new_entries: Array) -> void:
	for i in new_entries.size():
		if i < entries.size() and int(entries[i]) != int(new_entries[i]):
			_pop[i] = 0.0
	entries = new_entries.duplicate()
	_out = Rules.ruled_out(level, entries) if auto_cross else {}
	_clashes = Rules.clashes(level, entries)
	if still or not is_inside_tree():
		_settle()
	set_process(not _at_rest())
	queue_redraw()


func _settle() -> void:
	_pop.fill(1.0)
	_night = 1.0 if solved else 0.0
	_line = 99.0 if solved else 0.0


func _at_rest() -> bool:
	if coach_cell >= 0 and not still:
		return false
	if not is_equal_approx(_night, 1.0 if solved else 0.0) or (solved and _line < Rules.side(level)):
		return false
	for v in _pop:
		if v < 1.0:
			return false
	return true


func _process(delta: float) -> void:
	_time += delta
	for i in _pop.size():
		_pop[i] = move_toward(_pop[i], 1.0, delta / POP_S)
	_night = move_toward(_night, 1.0 if solved else 0.0, delta / NIGHT_S)
	_line = _line + delta / LINE_S if solved and _night >= 0.6 else (0.0 if not solved else _line)
	queue_redraw()
	if _at_rest():
		set_process(false)


func set_coach(cell: int) -> void:
	coach_cell = cell
	set_process(not _at_rest())
	queue_redraw()


# ── the finger ──────────────────────────────────────────────────────────────
## A press that leaves its square becomes a stroke over all the squares it meets.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_on = square_at(event.position)
			_stroking = false
		else:
			_finish_stroke.call_deferred()  # after the button has said that it was pressed
	elif event is InputEventMouseMotion and _pressed_on >= 0:
		var here := square_at(event.position)
		if here < 0 or (here == _pressed_on and not _stroking):
			return
		accept_event()
		if not _stroking:
			_stroking = true
			_last = _pressed_on
			stroke_started.emit(_pressed_on)
		if here != _last:
			for step in _between(_last, here):
				stroked.emit(step)
			_last = here


## Squares on the way from one to the other: a quick finger skips none.
func _between(from: int, to: int) -> Array:
	var n := Rules.side(level)
	var a := Vector2(from % n, from / n)
	var b := Vector2(to % n, to / n)
	var steps := int(maxf(absf(a.x - b.x), absf(a.y - b.y)))
	var out: Array = []
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps).round()
		out.append(int(p.y) * n + int(p.x))
	return out


func _finish_stroke() -> void:
	var was := _stroking
	_end_stroke()
	if was:
		stroke_ended.emit()


func _end_stroke() -> void:
	_pressed_on = -1
	_stroking = false
	_last = -1


func square_at(at: Vector2) -> int:
	var n := Rules.side(level)
	var p := ((at - _origin) / _side).floor()
	return -1 if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n else int(p.y) * n + int(p.x)


# ── places ──────────────────────────────────────────────────────────────────
func _place() -> void:
	if level.is_empty():
		return
	var n := Rules.side(level)
	_side = floorf(clampf(minf(size.x, size.y) / n, 18.0 if small else least_side(n), MAX_SIDE))
	_origin = ((size - Vector2.ONE * _side * n) * 0.5).floor()
	for i in cells.size():
		cells[i].position = _origin + Vector2(i % n, i / n) * _side
		cells[i].size = Vector2.ONE * _side
	queue_redraw()


func square_rect(i: int) -> Rect2:
	var n := Rules.side(level)
	return Rect2(_origin + Vector2(i % n, i / n) * _side, Vector2.ONE * _side)


## The middle of the board in screen coordinates, for the celebration.
func middle() -> Vector2:
	return global_position + size * 0.5


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if level.is_empty():
		return
	var n := Rules.side(level)
	var regions: Array = level["regions"]
	for i in entries.size():
		var r := square_rect(i)
		var wash: Color = P.WASHES[_washes[int(regions[i])]]
		draw_rect(r, wash.lerp(P.NIGHT, _night))
		if Display.high_contrast and _night < 1.0:
			Icons.engrave(self, r, _washes[int(regions[i])])
	_draw_lines(n, regions)
	if not hint_area.is_empty():
		for i in entries.size():
			if i not in hint_area:
				draw_rect(square_rect(i), Color(P.INK, 0.62))
	_draw_marks()
	for pair in _clashes:
		Icons.clash(self, square_rect(pair[0]).get_center(), square_rect(pair[1]).get_center(), _side)
	_draw_pointers()


## Thin lines between squares, thick ones between regions and round the board.
func _draw_lines(n: int, regions: Array) -> void:
	var thin := Color(P.INK, 0.28).lerp(Color(P.EDGE, 0.35), _night)
	var thick := P.INK.lerp(P.GOLD, _night)
	var pen := maxf(2.0, roundf(_side * 0.075)) * (1.3 if Display.high_contrast else 1.0)
	var span := _side * n
	for k in range(1, n):
		draw_line(_origin + Vector2(k * _side, 0), _origin + Vector2(k * _side, span), thin, 1.0)
		draw_line(_origin + Vector2(0, k * _side), _origin + Vector2(span, k * _side), thin, 1.0)
	for i in n * n:
		var r := square_rect(i)
		var half := Vector2.ONE * pen * 0.5
		if i % n < n - 1 and regions[i] != regions[i + 1]:
			draw_rect(Rect2(Vector2(r.end.x, r.position.y) - half, Vector2(pen, _side + pen)), thick)
		if i / n < n - 1 and regions[i] != regions[i + n]:
			draw_rect(Rect2(Vector2(r.position.x, r.end.y) - half, Vector2(_side + pen, pen)), thick)
	draw_rect(Rect2(_origin, Vector2.ONE * span).grow(-pen * 0.25), P.GOLD, false, pen)


func _draw_marks() -> void:
	var line := PackedVector2Array()
	if solved and _line > 0.0:
		var chain: Array = Constellation.chain(Rules.stars(entries), Rules.side(level))
		for k in mini(chain.size(), int(_line) + 1):
			line.append(square_rect(chain[k]).get_center())
		if int(_line) + 1 < chain.size():
			line.append(line[-1].lerp(square_rect(chain[int(_line) + 1]).get_center(), fmod(_line, 1.0)))
	if line.size() > 1:
		draw_polyline(line, Color(P.GOLD, 0.8), 2.5, true)
	for i in entries.size():
		var c := square_rect(i).get_center()
		var t := _pop[i]
		var grow := t * (1.0 + 0.6 * (1.0 - t)) + 0.2 * sin(t * PI)
		if int(entries[i]) == Rules.QUEEN:
			if _night < 0.5:
				Icons.crown(self, c, _side, grow * (1.0 - _night * 1.6))
			else:
				Icons.star(self, c, _side * 0.34 * (_night - 0.5) * 2.0, P.GOLD)
		elif int(entries[i]) == Rules.CROSS and _night < 1.0:
			Icons.cross(self, c, _side, Color(P.INK, 1.0 - _night), 0.15 * grow)
		elif _out.has(i) and _night < 1.0:
			Icons.cross(self, c, _side, Color(P.INK, 0.6 * (1.0 - _night)), 0.085)


func _draw_pointers() -> void:
	for i in hint_cells:
		_ring(square_rect(i).grow(-2.0), 5.0)
	if coach_cell >= 0:
		var beat := 0.0 if still else 0.5 + 0.5 * sin(_time * 4.0)
		_ring(square_rect(coach_cell).grow(-2.0 - 3.0 * beat), 5.0)


## Dark and light, so that it shows on every wash.
func _ring(r: Rect2, width: float) -> void:
	var ring := StyleBoxFlat.new()
	ring.bg_color = P.CLEAR
	ring.set_corner_radius_all(int(_side * 0.12))
	ring.border_color = P.INK
	ring.set_border_width_all(int(width + 1.0))
	draw_style_box(ring, r)
	ring.border_color = P.CREAM
	ring.set_border_width_all(int(width - 2.0))
	draw_style_box(ring, r.grow(-1.5))
