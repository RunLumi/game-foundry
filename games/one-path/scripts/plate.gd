extends Control
## The wall with the sign: every line a glass tube, every dot a joint. A finger drawn along the tubes
## lights them; the light reaches as far as the finger. When all are lit the sign comes on: light
## runs once along the whole path and the bricks around it glow. Shows a state; changes nothing in
## the game. One invisible button per dot serves the keyboard and screen readers.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Rules = preload("res://scripts/rules.gd")
const Tubes = preload("res://scripts/tubes.gd")
const Display = preload("res://scripts/display.gd")

signal touched(dot: int)
signal passed(dot: int)
signal released

const LEAST := 300.0  # the smallest wall, on the narrowest phone
const MOST := 620.0
const PAD := 28.0
const REACH := 44.0  # a tap takes the nearest dot within this distance
const STEP_S := 0.12
const ON_S := 0.9
const RUN_S := 1.3
const BEAT_S := 8.0  # the ring breathes this long after the last change, then the wall is still


## A layer above the tubes: first the light, which adds up, then the dots and signs on top of it.
class Layer extends Control:
	var paint: Callable

	func _init(how: Callable, adds: bool) -> void:
		paint = how
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if adds:
			var adding := CanvasItemMaterial.new()
			adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			material = adding

	func _draw() -> void:
		paint.call(self)


var level: Dictionary = {}
var path: Array = []
var cells: Array[Button] = []
var light := P.GOLD
var still := false  # reduced motion: every change is shown at once
var solved := false
var lost := false  # shows that the sign can no longer be finished
var small := false  # a picture in the "?" sheet
var hint_cells: Array = []
var crossed: Array = []
var coach_dot := -1

var _side := 300.0
var _origin := Vector2.ZERO
var _runs: Array = []
var _room: PackedFloat32Array = []  # how near a drawn finger must come to each dot
var _step := 1.0  # the newest tube fills with light
var _on := 0.0
var _run := 1.0
var _time := 0.0
var _quiet := 0.0  # seconds since something changed
var _covered := false  # a sheet lies over the wall
var _finger := Vector2.INF
var _from := Vector2.INF
var _halo: Layer
var _front: Layer
var _wall_light: GradientTexture2D


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	clip_contents = true
	resized.connect(_place)
	_halo = Layer.new(_draw_light, true)
	_front = Layer.new(_draw_front, false)
	for layer in [_halo, _front]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_wall_light = GradientTexture2D.new()
	_wall_light.gradient = fade
	_wall_light.fill = GradientTexture2D.FILL_RADIAL
	_wall_light.fill_from = Vector2(0.5, 0.5)
	_wall_light.fill_to = Vector2(1.0, 0.5)


## Opens a board: new buttons, everything at rest.
func open(new_level: Dictionary, new_path: Array, new_light: Color) -> void:
	level = new_level
	light = new_light
	for old in cells:
		remove_child(old)
		old.queue_free()
	cells = []
	_finger = Vector2.INF
	for i in level["points"].size():
		var cell := Button.new()
		cell.name = "Dot%d" % i
		cell.focus_mode = Control.FOCUS_ALL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the wall itself follows the finger
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			cell.add_theme_stylebox_override(item, StyleBoxEmpty.new())
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.CREAM
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(22)
		cell.add_theme_stylebox_override("focus", ring)
		cell.pressed.connect(func() -> void: touched.emit(i))
		add_child(cell)
		cells.append(cell)
	path = []
	show_path(new_path)
	_settle()
	_place()


func show_path(new_path: Array) -> void:
	_step = 0.0 if new_path.size() == path.size() + 1 and new_path.size() > 1 else 1.0
	path = new_path.duplicate()
	if still or not is_inside_tree():
		_settle()
	wake()


## A sheet over the wall stops it: nothing is drawn that nobody sees.
func cover(covered: bool) -> void:
	_covered = covered
	wake()


func wake() -> void:
	_quiet = 0.0
	_redraw()


func _redraw() -> void:
	set_process(not _covered and not _at_rest())
	queue_redraw()
	_halo.queue_redraw()
	_front.queue_redraw()


func _settle() -> void:
	_step = 1.0
	_on = 1.0 if solved else 0.0
	_run = 1.0


func _at_rest() -> bool:
	return _light_rests() and not _breathes()


## The pointer and the end of the light breathe for a while.
func _breathes() -> bool:
	return not still and _quiet < BEAT_S and (coach_dot >= 0 or (not path.is_empty() and not solved))


func _light_rests() -> bool:
	return _step >= 1.0 and _run >= 1.0 and is_equal_approx(_on, 1.0 if solved else 0.0)


func _process(delta: float) -> void:
	var resting := _light_rests()
	_time += delta
	_step = move_toward(_step, 1.0, delta / STEP_S)
	var was := _on
	_on = move_toward(_on, 1.0 if solved else 0.0, delta / ON_S)
	if solved and was == 0.0 and _on > 0.0:
		_run = 0.0
	_run = move_toward(_run, 1.0, delta / RUN_S)
	_quiet += delta
	if resting and _light_rests():
		_front.queue_redraw()  # only the ring moves: the wall and the tubes stay as they are
		set_process(not _covered and not _at_rest())
	else:
		_redraw()


func set_coach(dot: int) -> void:
	coach_dot = dot
	wake()


# ── the finger ──────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if small:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var dot := dot_at(event.position)
			_from = event.position
			if dot >= 0:
				touched.emit(dot)
			_finger = event.position
		elif _finger != Vector2.INF:
			lift()
			released.emit()
		wake()
	elif event is InputEventMouseMotion and _finger != Vector2.INF:
		accept_event()
		_follow(event.position)
		_finger = event.position
		wake()


## A quick finger skips no dot: the way since the last event is walked in short steps.
func _follow(to: Vector2) -> void:
	var steps := maxi(1, ceili(_from.distance_to(to) / 6.0))
	for k in range(1, steps + 1):
		var at := _from.lerp(to, float(k) / steps)
		for i in level["points"].size():
			if at.distance_to(spot(i)) <= _room[i] and (path.is_empty() or i != path[-1]) and _follows(at, i):
				passed.emit(i)
	_from = to


func lift() -> void:
	_finger = Vector2.INF


func dot_at(at: Vector2) -> int:
	var best := -1
	for i in level["points"].size():
		if at.distance_to(spot(i)) <= REACH and (best < 0 or at.distance_to(spot(i)) < at.distance_to(spot(best))):
			best = i
	return best


# ── places ──────────────────────────────────────────────────────────────────
func _place() -> void:
	if level.is_empty():
		return
	_side = minf(minf(size.x, size.y), MOST) - (14.0 if small else PAD) * 2.0
	_origin = (size - Vector2.ONE * _side) * 0.5
	_runs = level["edges"].map(func(e: Array) -> PackedVector2Array: return Tubes.run(spot(e[0]), spot(e[1]), e[3]))
	_room.resize(cells.size())
	for i in cells.size():
		cells[i].size = Vector2(44, 44)
		cells[i].position = spot(i) - Vector2(22, 22)
		_room[i] = _room_of(i)
	wake()


## Under half the way to the next dot, so that no place belongs to two dots.
func _room_of(dot: int) -> float:
	var least := INF
	for i in cells.size():
		if i != dot:
			least = minf(least, spot(dot).distance_to(spot(i)) * 0.5 - 1.0)
	return clampf(least, 12.0, 30.0)


## True when the finger follows the tube to this dot and not another one that leaves from here: a
## tube may run close by a dot it does not lead to.
func _follows(at: Vector2, dot: int) -> bool:
	if path.is_empty():
		return true
	var rest := Rules.left(level, path)
	var here := INF
	var other := INF
	for way in level["near"][path[-1]] + _way_back():
		var far := _off(at, _runs[way[0]])
		if way[1] == dot:
			here = minf(here, far)
		elif rest[way[0]] > 0 or [way] == _way_back():
			other = minf(other, far)
	return here < INF and here <= other + 1.0


## The line that sliding back would put out, as [[line, dot]].
func _way_back() -> Array:
	return [[Rules.line(level, path[-2], path[-1]), path[-2]]] if path.size() > 1 else []


static func _off(at: Vector2, points: PackedVector2Array) -> float:
	var least := INF
	for k in points.size() - 1:
		least = minf(least, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[k], points[k + 1])))
	return least


func spot(dot: int) -> Vector2:
	return _origin + level["points"][dot] * _side


## The middle of the sign in screen coordinates, for the celebration.
func middle() -> Vector2:
	return global_position + size * 0.5


func _wide() -> float:
	return clampf(_side / 52.0, 3.0, 10.0)


# ── drawing ─────────────────────────────────────────────────────────────────
## Lit tubes in the order of the path: [points, how much of it is lit].
func _lit_runs() -> Array:
	var out: Array = []
	var passes := {}
	for k in range(1, path.size()):
		var number := Rules.line(level, path[k - 1], path[k])
		var points: PackedVector2Array = _runs[number]
		if level["edges"][number][2] == Rules.TWICE:
			points = Tubes.beside(points, _wide() * (1.15 if passes.has(number) else -1.15))
		passes[number] = true
		if level["edges"][number][0] != path[k - 1]:
			points = points.duplicate()
			points.reverse()
		out.append([points, _step if k == path.size() - 1 else 1.0])
	return out


func _draw() -> void:
	if level.is_empty():
		return
	_draw_wall()
	var wide := _wide()
	var strong := Display.high_contrast
	for i in _runs.size():
		if level["edges"][i][2] == Rules.TWICE:
			for by in [-1.15, 1.15]:
				Tubes.dark(self, Tubes.beside(_runs[i], wide * by), wide * 0.85, strong)
		else:
			Tubes.dark(self, _runs[i], wide, strong)
	for item in _lit_runs():
		Tubes.lit(self, Tubes.part(item[0], item[1]), wide, light)
	if _finger != Vector2.INF and not path.is_empty() and not solved:
		draw_line(spot(path[-1]), _finger, Color(light, 0.55), wide * 0.8, true)


func _draw_front(on: CanvasItem) -> void:
	if level.is_empty():
		return
	var wide := _wide()
	for i in _runs.size():
		if level["edges"][i][2] == Rules.ONE_WAY:
			Tubes.arrows(on, _runs[i], wide, P.CREAM)
	for i in crossed:
		Icons.cross(on, Tubes.part(_runs[i], 0.5)[-1], 60.0, P.INK, 0.2)
		Icons.cross(on, Tubes.part(_runs[i], 0.5)[-1], 44.0, P.WARN, 0.24)
	_draw_dots(on, wide)


func _draw_wall() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = P.WALL
	box.set_corner_radius_all(18)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var high := 26.0 if not small else 18.0
	var row := 0
	var y := high * 0.5
	while y < size.y - 4.0:
		draw_line(Vector2(6, y), Vector2(size.x - 6, y), P.JOINT, 1.5)
		var x := high * (1.2 if row % 2 else 2.4)
		while x < size.x - 6.0:
			draw_line(Vector2(x, y), Vector2(x, minf(y + high, size.y - 4.0)), P.JOINT, 1.5)
			x += high * 2.4
		y += high
		row += 1


## Joints: pale while dark, in the light's color once met. You are at the large ring; the start keeps
## a square frame, so neither needs its color to be known.
func _draw_dots(on: CanvasItem, wide: float) -> void:
	var met := {}
	for i in path:
		met[i] = true
	for i in cells.size():
		var at := spot(i)
		var here: bool = not path.is_empty() and i == path[-1] and not solved
		on.draw_circle(at, wide * 1.5 + 2.5, P.INK, true, -1.0, true)
		on.draw_circle(at, wide * 1.5, light if met.has(i) else P.CREAM, true, -1.0, true)
		if not met.has(i):
			on.draw_circle(at, wide * 0.75, P.INK, true, -1.0, true)
		if not path.is_empty() and i == path[0] and not solved:
			var frame := Rect2(at - Vector2.ONE * wide * 2.6, Vector2.ONE * wide * 5.2)
			on.draw_rect(frame, P.INK, false, 5.0)
			on.draw_rect(frame, P.CREAM, false, 2.5)
		if here:
			var beat := (0.5 + 0.5 * sin(_time * 3.6)) * _breath()
			_ring(on, at, wide * 2.5 + beat * 2.0, light if not lost else P.WARN)
	for i in hint_cells:
		_ring(on, spot(i), wide * 3.6, P.CREAM)
	if coach_dot >= 0:
		_ring(on, spot(coach_dot), wide * 3.0 + 4.0 * (0.5 + 0.5 * sin(_time * 4.0)) * _breath(), P.CREAM)


## Fades out before the ring comes to rest, so that it does not stop with a jerk.
func _breath() -> float:
	return clampf(BEAT_S - _quiet, 0.0, 1.0) if _breathes() else 0.0


func _ring(on: CanvasItem, at: Vector2, r: float, ink: Color) -> void:
	on.draw_arc(at, r, 0.0, TAU, 40, P.INK, 6.5, true)
	on.draw_arc(at, r, 0.0, TAU, 40, ink, 3.5, true)


func _draw_light(on: CanvasItem) -> void:
	if level.is_empty():
		return
	var wide := _wide()
	if _on > 0.0:
		on.draw_texture_rect(_wall_light, Rect2(_origin - Vector2.ONE * _side * 0.3, Vector2.ONE * _side * 1.6), false, Color(light, 0.55 * _on))
	var lit := _lit_runs()
	# Where many tubes meet their light adds up; the more there are, the less each one gives.
	var most: int = level["near"].map(func(ways: Array) -> int: return ways.size()).max()
	var crowd := minf(1.0, 4.5 / most)
	for item in lit:
		Tubes.glow(on, Tubes.part(item[0], item[1]), wide, light, (0.8 + 0.7 * _on) * crowd)
	if solved and _run < 1.0 and not lit.is_empty():
		var at := _run * lit.size()
		var item: Array = lit[mini(int(at), lit.size() - 1)]
		var head := Tubes.part(item[0], fmod(at, 1.0))[-1]
		for ring in [[7.0, 0.10], [4.0, 0.2], [2.0, 0.5]]:
			on.draw_circle(head, wide * ring[0], Color(1, 1, 1, ring[1]), true, -1.0, true)
