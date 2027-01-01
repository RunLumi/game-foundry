extends Control
## The board: one string of beads for each row, pearls and jets between them, on a tray of wet slate.
## A bead clears when every pair around it is right and its number stands once in its column. Beads
## are transparent buttons, so focus, keyboard and screen readers work; all that one sees is drawn here.
## A bead is tapped, or pulled along its string with a finger.

signal tapped(cell: int)
signal dropped(from: int, to: int)

const P = preload("res://scripts/palette.gd")
const Amber = preload("res://scripts/amber.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const SWAP_S := 0.20
const CLEAR_S := 0.45
const SHINE_S := 1.1
const PULL := 0.24  # a finger that moves less than this share of a place has tapped

var level: Dictionary = {}
var entries: Array = []
var knots: Array = []
var places: Array[Button] = []
var selected := -1
var hint_cells: Array = []
var hint_area: Array = []
var solved := false
var still := false   # no motion
var small := false   # a picture in the "?" sheet
var font: Font

var _light: Array = []    # per bead: 0 cloudy, 1 clear
var _lit: Array = []
var _shift := {}          # cell -> where its bead still is on its way, in squares
var _shine := 1.0
var _move: Tween
var _glow: Tween
var _pull := -1           # the bead under the finger
var _pull_from := Vector2.ZERO
var _pull_by := 0.0
var _pulling := false
var _handled := false     # this finger has done its work; the button's own "pressed" adds nothing
var _was := -1           # the bead that was chosen before the pull


func _init() -> void:
	resized.connect(_place)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(new_level: Dictionary, new_entries: Array, new_knots: Array) -> void:
	_stop()
	level = new_level
	entries = new_entries
	knots = new_knots
	selected = -1
	hint_cells = []
	hint_area = []
	var n: int = level["size"]
	while places.size() > n * n:
		var last: Button = places.pop_back()
		remove_child(last)
		last.queue_free()
	while places.size() < n * n:
		places.append(_place_button(places.size()))
	_lit = Rules.lit(level, entries)
	_light = _lit.map(func(on: bool) -> float: return 1.0 if on else 0.0)
	_place()


func _stop() -> void:
	for tween in [_move, _glow]:
		if tween != null:
			tween.kill()
	_shift = {}
	_shine = 1.0
	_pull = -1
	_pulling = false


func _place_button(index: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.toggle_mode = true  # so that a screen reader can say which bead is chosen
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = P.RING
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(10)
	b.add_theme_stylebox_override("focus", ring)
	b.gui_input.connect(_finger.bind(index))
	b.pressed.connect(func() -> void:
		if not _handled:
			tapped.emit(index))
	add_child(b)
	return b


# ── pulling a bead along its string ─────────────────────────────────────────
## Positions come from the events themselves, in the space of the button under the finger.
func _finger(event: InputEvent, cell: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pulling = false
			_handled = false
			_pull = cell if not solved and not is_tied(cell) else -1
			_pull_by = 0.0
			_pull_from = event.position
		else:
			_finger_up()
	elif event is InputEventMouseMotion and _pull >= 0:
		var by: Vector2 = event.position - _pull_from
		if not _pulling and absf(by.x) > PULL * unit() and absf(by.x) > absf(by.y):
			_pulling = true
			_was = selected
			selected = _pull
		if _pulling:
			var n: int = level["size"]
			_pull_by = clampf(by.x / unit(), -float(_pull % n), float(n - 1 - _pull % n))
			queue_redraw()


func _finger_up() -> void:
	var from := _pull
	var to := target()
	var by := _pull_by
	_handled = _pulling
	_pull = -1
	_pull_by = 0.0
	if _pulling:
		_pulling = false
		(func() -> void: _handled = false).call_deferred()  # after the button's own "pressed"
		if to == from:
			selected = _was  # let go over its own place: that was a tap with an unsteady finger
			tapped.emit(from)
		else:
			if not is_tied(to):
				_shift[from] = Vector2(by, 0)  # the bead goes on from under the finger
			dropped.emit(from, to)
	queue_redraw()


## The place over which the pulled bead hangs.
func target() -> int:
	return _pull + roundi(_pull_by)


# ── what the board shows ────────────────────────────────────────────────────
func is_tied(cell: int) -> bool:
	return level["tied"].has(cell) or int(knots[cell]) > 0


func is_lit(cell: int) -> bool:
	return _lit[cell]


## Shows a changed board: beads travel to their new places, then clear or cloud over. Returns how
## many beads are newly clear.
func show_entries(new_entries: Array, new_knots: Array) -> int:
	var n: int = level["size"]
	var finger := _shift.duplicate()
	_stop()
	if not still and is_inside_tree():
		for cell in new_entries.size():
			if new_entries[cell] != entries[cell]:
				var row: int = cell - cell % n
				var was := row + entries.slice(row, row + n).find(new_entries[cell])
				_shift[cell] = Vector2(was - cell, 0) + finger.get(was, Vector2.ZERO)
	entries = new_entries
	knots = new_knots
	var before := _lit
	_lit = Rules.lit(level, entries)
	var fresh: Array = range(_lit.size()).filter(func(c: int) -> bool: return _lit[c] and not before[c])
	for cell in _lit.size():
		_light[cell] = 0.0 if not _lit[cell] or fresh.has(cell) and not still else 1.0
	if not _shift.is_empty():
		_travel()
	if not fresh.is_empty() and not still and is_inside_tree():
		_clear_up(fresh)
	queue_redraw()
	return fresh.size()


func _travel() -> void:
	var from := _shift.duplicate()
	_move = create_tween()
	_move.tween_method(func(t: float) -> void:
		for cell in from:
			var rise := -sin(t * PI) * 0.34 * (1.0 if from[cell].x < 0.0 else -1.0)  # one over, one under
			_shift[cell] = Vector2(from[cell].x * (1.0 - t), rise if absf(from[cell].x) > 0.6 else 0.0)
		queue_redraw(), 0.0, 1.0, SWAP_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_callback(func() -> void:
		_shift = {}
		queue_redraw())


func _clear_up(fresh: Array) -> void:
	_glow = create_tween()
	_glow.tween_interval(SWAP_S * 0.8)
	if solved:
		_shine = 0.0
	_glow.tween_method(func(t: float) -> void:
		for cell in fresh:
			_light[cell] = t if _lit[cell] else 0.0
		queue_redraw(), 0.0, 1.0, CLEAR_S)
	if solved:
		_glow.tween_method(func(t: float) -> void:
			_shine = t
			queue_redraw(), 0.0, 1.0, SHINE_S)


func moving() -> bool:
	return _move != null and _move.is_running() or _glow != null and _glow.is_running()


# ── places ──────────────────────────────────────────────────────────────────
func side() -> float:
	return minf(size.x, size.y)


func unit() -> float:
	return (side() - 8.0) / float(level["size"])


func _origin() -> Vector2:
	return (size - Vector2(side(), side())) * 0.5 + Vector2(4, 4)


func rect_of(cell: int) -> Rect2:
	var n: int = level["size"]
	return Rect2(_origin() + Vector2(cell % n, cell / n) * unit(), Vector2(unit(), unit()))


func _place() -> void:
	if level.is_empty():
		return
	for i in places.size():
		var r := rect_of(i)
		places[i].position = r.position
		places[i].size = r.size
	queue_redraw()


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if level.is_empty():
		return
	var n: int = level["size"]
	var u := unit()
	var tray := StyleBoxFlat.new()
	tray.bg_color = P.TRAY
	tray.border_color = P.TRAY_EDGE
	tray.set_border_width_all(3)
	tray.set_corner_radius_all(int(u * 0.34))
	draw_style_box(tray, Rect2(_origin() - Vector2(4, 4), Vector2(side(), side())))
	if selected >= 0 and not solved:
		var row := StyleBoxFlat.new()
		row.bg_color = P.ROW
		row.set_corner_radius_all(int(u * 0.3))
		draw_style_box(row, Rect2(_origin() + Vector2(2, selected / n * u + 2), Vector2(u * n - 4, u - 4)))
	for cell in hint_area:
		_wash(rect_of(int(cell)), u)
	_strings(n, u)
	var over: Array = []  # beads on their way, and the one under the finger, lie on top
	for cell in n * n:
		if _shift.has(cell) or _pulling and cell == _pull or cell == selected and not solved:
			over.append(cell)
		else:
			_bead(cell, u)
	_dots(u)
	for cell in over:
		_bead(cell, u)
	for cell in hint_cells:
		_ring(rect_of(int(cell)).get_center(), u * 0.47)
	if solved and _shine < 1.0:
		_sweep(n, u)


func _strings(n: int, u: float) -> void:
	for r in n:
		var y := _origin().y + (r + 0.5) * u
		draw_line(Vector2(_origin().x + u * 0.12, y), Vector2(_origin().x + n * u - u * 0.12, y), P.RING if Display.high_contrast else P.STRING, maxf(1.5, u * 0.035))
	for edge in level["edges"]:
		if edge[2] == ".":
			continue
		var a := rect_of(edge[0]).get_center()
		var b := rect_of(edge[1]).get_center()
		var right := Rules.pair_ok(edge, entries)
		if right:
			draw_line(a, b, P.GOLD, maxf(3.0, u * 0.085))
		elif edge[1] - edge[0] > 1:
			draw_line(a, b, Color(P.STRING, 0.55), maxf(1.5, u * 0.03))


func dot_radius(u: float) -> float:
	return maxf(4.0 if small else 6.0, u * 0.125)


func _dots(u: float) -> void:
	for edge in level["edges"]:
		var c := (rect_of(edge[0]).get_center() + rect_of(edge[1]).get_center()) * 0.5
		var right := Rules.pair_ok(edge, entries)
		if edge[2] != ".":
			if right:
				draw_circle(c, dot_radius(u) + maxf(1.5, u * 0.035), P.GOLD, true, -1.0, true)
			Amber.dot(self, edge[2], c, dot_radius(u))
		elif not right:
			Amber.missing(self, c, dot_radius(u) * (1.0 if Display.high_contrast else 0.8))


func _bead(cell: int, u: float) -> void:
	var c: Vector2 = rect_of(cell).get_center() + _shift.get(cell, Vector2.ZERO) * u
	var r := u * 0.415
	if _pulling and cell == _pull:
		c.x += _pull_by * u
		_ring(rect_of(target()).get_center(), r)
	if cell == selected and not solved:
		r *= 1.1
		draw_circle(c + Vector2(0, r * 0.16), r * 1.04, Color(P.TRAY_EDGE, 0.55), true, -1.0, true)
	Amber.bead(self, c, r, _light[cell], int(entries[cell]) * 3 + cell)
	if Display.high_contrast:  # a plain light ground under the number, and a clear edge
		draw_circle(c, r * 0.66, Color(P.RING, 0.82 if _light[cell] < 1.0 else 0.5), true, -1.0, true)
		if _light[cell] < 1.0:
			_ring(c, r, P.STRING)
	if level["tied"].has(cell):
		Amber.clasp(self, c, r)
	if cell == selected and not solved:
		_ring(c, r * 1.06)
	var px := clampi(int(u * 0.52), 15 if small else 20, 64)
	var text := str(int(entries[cell]))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, c + Vector2(-wide * 0.5, px * 0.335), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.DIGIT, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)
	if int(knots[cell]) > 0:
		Amber.knot(self, c + Vector2(r * 0.68, -r * 0.68), maxf(7.0, u * 0.15))


func _ring(c: Vector2, r: float, ink: Color = P.RING) -> void:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = ink
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(int(r * 0.72))
	draw_style_box(ring, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))


## The places a hint speaks of.
func _wash(r: Rect2, u: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(P.RING, 0.22)
	box.set_corner_radius_all(int(u * 0.3))
	draw_style_box(box, r.grow(-1.0))


func _sweep(n: int, u: float) -> void:
	for cell in n * n:
		var at := float(cell / n + cell % n) / (2.0 * n)
		var glow := 1.0 - absf(_shine * 1.4 - 0.2 - at) * 5.0
		if glow > 0.0:
			draw_circle(rect_of(cell).get_center(), u * 0.40, Color(1, 0.97, 0.82, glow * 0.6), true, -1.0, true)
