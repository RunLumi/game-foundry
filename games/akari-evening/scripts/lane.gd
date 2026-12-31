extends Control
## The board: a lane of dark squares and houses, drawn in one piece, with one invisible button per
## square on top (touch, keyboard and screen reader). Light runs out from a new lamp square by
## square and fades with distance. Shows a state; changes nothing in the game.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")

signal tapped(index: int)

const MIN_SIDE := 44.0
const MAX_SIDE := 96.0
const RUN_S := 0.045  # the light needs this long for one square
const FADE_S := 0.16
const LAMP_S := 0.22

var level: Dictionary = {}
var entries: Array = []
var cells: Array[Button] = []
var still := false  # reduced motion: every change is shown at once
var dark := P.HOURS[0]["square"] as Color
var font: Font
var solved := false
var small := false  # a picture in the "?" sheet: squares may be smaller than a finger
var hint_cell := -1
var hint_area: Array = []
var coach_cell := -1

var _side := 48.0
var _origin := Vector2.ZERO
var _reach: Array = []  # distance to the nearest lamp that lights the square, -1 when dark
var _glow: PackedFloat32Array = []
var _wait: PackedFloat32Array = []
var _lamp: PackedFloat32Array = []
var _time := 0.0
var _pool: GradientTexture2D


func _init() -> void:
	resized.connect(_place)
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	var ramp := Gradient.new()
	ramp.set_color(0, Color(P.FLAME, 0.75))
	ramp.set_color(1, Color(P.LAMP, 0.0))
	_pool = GradientTexture2D.new()
	_pool.gradient = ramp
	_pool.fill = GradientTexture2D.FILL_RADIAL
	_pool.fill_from = Vector2(0.5, 0.5)
	_pool.fill_to = Vector2(1.0, 0.5)
	_pool.width = 128
	_pool.height = 128


## Opens a board: new buttons, everything at rest.
func open(new_level: Dictionary, new_entries: Array) -> void:
	level = new_level
	for old in cells:
		remove_child(old)
		old.queue_free()
	cells = []
	var n := Rules.size_of(level)
	custom_minimum_size.y = MIN_SIDE * n
	for i in n * n:
		var cell := Button.new()
		cell.name = "Square%d" % i
		cell.focus_mode = Control.FOCUS_ALL
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			cell.add_theme_stylebox_override(item, StyleBoxEmpty.new())
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.CREAM
		ring.set_border_width_all(4)
		ring.set_corner_radius_all(8)
		cell.add_theme_stylebox_override("focus", ring)
		cell.pressed.connect(func() -> void: tapped.emit(i))
		add_child(cell)
		cells.append(cell)
	_glow.resize(n * n)
	_wait.resize(n * n)
	_lamp.resize(n * n)
	_wait.fill(0.0)
	show_entries(new_entries, -1)
	for i in n * n:
		_glow[i] = 1.0 if _reach[i] >= 0 else 0.0
		_lamp[i] = 1.0 if int(entries[i]) == 1 else 0.0
	_place()


## Shows the entries. `from` is the square just changed: new light starts there.
func show_entries(new_entries: Array, from: int = -1) -> void:
	entries = new_entries.duplicate()
	_reach = _distances()
	var n := Rules.size_of(level)
	for i in n * n:
		_wait[i] = 0.0
		if from >= 0 and _reach[i] >= 0 and _glow[i] < 1.0:
			_wait[i] = RUN_S * (absi(i / n - from / n) + absi(i % n - from % n))
		if int(entries[i]) != 1:
			_lamp[i] = 0.0
	if still or not is_inside_tree():
		_settle()
	set_process(not _at_rest())
	queue_redraw()


func _settle() -> void:
	for i in _glow.size():
		_glow[i] = 1.0 if _reach[i] >= 0 else 0.0
		_lamp[i] = 1.0 if int(entries[i]) == 1 else 0.0
		_wait[i] = 0.0


func _at_rest() -> bool:
	if coach_cell >= 0 and not still:
		return false
	for i in _glow.size():
		if not is_equal_approx(_glow[i], 1.0 if _reach[i] >= 0 else 0.0) or (int(entries[i]) == 1 and _lamp[i] < 1.0):
			return false
	return true


func _process(delta: float) -> void:
	_time += delta
	for i in _glow.size():
		if _wait[i] > 0.0:
			_wait[i] = maxf(0.0, _wait[i] - delta)
			continue
		_glow[i] = move_toward(_glow[i], 1.0 if _reach[i] >= 0 else 0.0, delta / FADE_S)
		if int(entries[i]) == 1:
			_lamp[i] = move_toward(_lamp[i], 1.0, delta / LAMP_S)
	queue_redraw()
	if _at_rest():
		set_process(false)


func set_coach(cell: int) -> void:
	coach_cell = cell
	set_process(not _at_rest())
	queue_redraw()


## Steps from each square to the nearest lamp that lights it; -1 for dark squares and houses.
func _distances() -> Array:
	var n := Rules.size_of(level)
	var walls := Rules.wall_map(level)
	var out: Array = []
	out.resize(n * n)
	out.fill(-1)
	for lamp in Rules.lamps(entries):
		out[lamp] = 0
		for way in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var at: Vector2i = Vector2i(lamp % n, lamp / n) + way
			var steps := 1
			while at.x >= 0 and at.x < n and at.y >= 0 and at.y < n and not walls.has(at.y * n + at.x):
				var p: int = at.y * n + at.x
				if out[p] < 0 or steps < out[p]:
					out[p] = steps
				at += way
				steps += 1
	return out


func _place() -> void:
	if level.is_empty():
		return
	var n := Rules.size_of(level)
	_side = floorf(clampf(minf(size.x, size.y) / n, 20.0 if small else MIN_SIDE, MAX_SIDE))
	_origin = ((size - Vector2.ONE * _side * n) * 0.5).floor()
	for i in cells.size():
		cells[i].position = _origin + Vector2(i % n, i / n) * _side
		cells[i].size = Vector2.ONE * _side
	queue_redraw()


func square_rect(i: int) -> Rect2:
	var n := Rules.size_of(level)
	return Rect2(_origin + Vector2(i % n, i / n) * _side, Vector2.ONE * _side)


## The middle of the board in screen coordinates, for the celebration.
func middle() -> Vector2:
	return global_position + size * 0.5


func _draw() -> void:
	if level.is_empty():
		return
	var walls := Rules.wall_map(level)
	var radius := maxf(4.0, _side * 0.1)
	var tile := StyleBoxFlat.new()
	tile.set_corner_radius_all(int(radius))
	for i in entries.size():
		if walls.has(i):
			continue
		var r := square_rect(i).grow(-1.5)
		var lit := _lit_colour(i)
		tile.bg_color = dark.lerp(lit, _glow[i])
		tile.border_color = P.CREAM if Display.high_contrast else dark.lightened(0.16).lerp(lit.lightened(0.2), _glow[i])
		tile.set_border_width_all(2 if Display.high_contrast else 1)
		draw_style_box(tile, r)
	for i in entries.size():
		if _lamp[i] > 0.0:
			var reach := _side * 1.25 * _lamp[i]
			var c := square_rect(i).get_center()
			draw_texture_rect(_pool, Rect2(c - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false)
	for i in entries.size():  # the lamp's own square stays dark, so that the globe stands out
		if int(entries[i]) == 1:
			tile.bg_color = dark.lerp(P.LAMP_SQUARE, _lamp[i])
			tile.border_color = P.LAMP
			tile.set_border_width_all(2)
			draw_style_box(tile, square_rect(i).grow(-1.5))
	for w in walls:
		Icons.house(self, square_rect(w), walls[w], Rules.wall_state(level, entries, w), solved, font)
	var clashing: Array = _clashes()
	for pair in clashing:
		Icons.clash(self, square_rect(pair[0]).get_center(), square_rect(pair[1]).get_center(), _side)
	for i in entries.size():
		var c := square_rect(i).get_center()
		if int(entries[i]) == 1:
			var t := _lamp[i]
			Icons.lantern(self, c, _side, t * (1.0 + 0.5 * (1.0 - t)) + 0.25 * sin(t * PI))
		elif int(entries[i]) == 2:
			Icons.cross(self, c, _side, P.CREAM if _glow[i] < 0.5 else P.INK)
	_draw_pointers()


func _lit_colour(i: int) -> Color:
	if int(entries[i]) == 1:
		return P.LAMP_SQUARE
	return P.LIT_NEAR.lerp(P.LIT_FAR, clampf((float(_reach[i]) - 1.0) / 4.0, 0.0, 1.0))


## Pairs of neighbouring lamps that shine on each other.
func _clashes() -> Array:
	var n := Rules.size_of(level)
	var walls := Rules.wall_map(level)
	var lamps := Rules.lamps(entries)
	var out: Array = []
	for i in lamps.size():
		for j in range(i + 1, lamps.size()):
			if Rules.visible(lamps[i], lamps[j], walls, n):
				out.append([lamps[i], lamps[j]])
	return out


## The hint and the first-board pointer: rings and an arrow, dark and light so that they show on
## every square.
func _draw_pointers() -> void:
	for i in hint_area:
		if i != hint_cell:
			_ring(square_rect(i).grow(-2.0), 3.0)
	if hint_cell >= 0:
		_ring(square_rect(hint_cell).grow(1.0), 5.0)
	if coach_cell >= 0:
		var beat := 0.0 if still else 0.5 + 0.5 * sin(_time * 4.0)
		_ring(square_rect(coach_cell).grow(-2.0 - 3.0 * beat), 4.0)


func _ring(r: Rect2, width: float) -> void:
	var ring := StyleBoxFlat.new()
	ring.bg_color = P.CLEAR
	ring.set_corner_radius_all(int(_side * 0.14))
	ring.border_color = P.INK
	ring.set_border_width_all(int(width + 2.0))
	draw_style_box(ring, r.grow(1.0))
	ring.border_color = P.CREAM
	ring.set_border_width_all(int(width - 1.0))
	draw_style_box(ring, r)
