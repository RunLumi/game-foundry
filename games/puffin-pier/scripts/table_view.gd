extends Control
## Draws the table and turns fingers into places on it. The planks, rails and posts are drawn once
## (Ground); birds, puck, lamps and chalk are drawn when they move. The same finger keeps the same
## bird wherever it wanders, also off the table. Always drawn left to right, in every language.

signal touched  # a finger came down or left

const Sim = preload("res://scripts/sim.gd")
const Bird = preload("res://scripts/bird.gd")
const Palette = preload("res://scripts/palette.gd")

const RAIL := 7.0  # units of rail round the table
const AHEAD := 5.0  # the bird stands this far ahead of the fingertip, so it is never covered
const KEY_SPEED := 150.0

var plain: Dictionary = {}:  # the look's own colours; pal is what is drawn
	set(value):
		plain = value
		pal = Palette.strong(value) if strong else value
var pal: Dictionary = {}
var unit := 3.0
var layout: Dictionary = {}
var goal_half := [21.0, 21.0]
var radii := [8.5, 8.5]
var dress := [0, 1]
var to_win := 5
var goals := [0, 0]
var two := false
var enabled := true  # false while a sheet is open or the game is over
var puck := Vector2(50, 109)
var mallets := [Vector2(50, 134), Vector2(50, 16)]
var speeds := [0.0, 0.0]
var path := PackedVector2Array()  # the way of the last goal, in chalk
var waiting := true  # nobody touches: a ring shows where to put a finger
var flash := 0.0  # 1 just after a goal, falling to 0
var scorer := -1
var strong := false  # High contrast is on
var sparks: Array = []  # [where, force 0..1, age in seconds, is a bell]
var streak := PackedVector2Array()  # where the puck has just been, newest first
var ground: Control
var _copy_is_mine := false
var fingers := {}  # finger index -> side
var at := {}  # side -> where its finger is, in units
var keys_held := false
var at_keys := Vector2.ZERO  # where the keys want the near bird


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # fingers are followed in _input
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _ready() -> void:
	ground = Ground.new()
	ground.view = self
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ground)


static func dims(u: float) -> Vector2:
	return Vector2(Sim.W + 2.0 * RAIL, Sim.H + 2.0 * RAIL) * u


func set_unit(u: float) -> void:
	if is_equal_approx(u, unit) and custom_minimum_size == dims(u):
		return
	unit = u
	custom_minimum_size = dims(u)
	redraw_all()


## High contrast: a plain white table, black puck and chalk, no waves or holes.
func contrast(on: bool) -> void:
	if on == strong:
		return
	strong = on
	pal = Palette.strong(plain) if on else plain
	redraw_all()


func redraw_all() -> void:
	queue_redraw()
	if ground != null:
		ground.queue_redraw()


func to_px(p: Vector2) -> Vector2:
	return (p + Vector2(RAIL, RAIL)) * unit


func to_units(p: Vector2) -> Vector2:
	return p / unit - Vector2(RAIL, RAIL)


# ── fingers ─────────────────────────────────────────────────────────────────
## Two people both have to be there: when either lifts a finger, everything waits.
func live() -> bool:
	return at.size() == 2 if two else not at.is_empty() or keys_held


func let_go() -> void:
	fingers.clear()
	at.clear()
	keys_held = false


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		# The engine's mouse copy of the first touch: swallow it only when that touch began on the table.
		if e is InputEventMouseButton and e.pressed:
			_copy_is_mine = enabled and Rect2(Vector2.ZERO, size).has_point(make_input_local(e).position)
		if _copy_is_mine:
			get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		_finger(e.index, make_input_local(e).position, e.pressed)
	elif e is InputEventScreenDrag:
		_drag(e.index, make_input_local(e).position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_finger(-1, make_input_local(e).position, e.pressed)
	elif e is InputEventMouseMotion:
		_drag(-1, make_input_local(e).position)


func _finger(index: int, p: Vector2, down: bool) -> void:
	if not down:
		if fingers.has(index):
			at.erase(fingers[index])
			fingers.erase(index)
			get_viewport().set_input_as_handled()
			touched.emit()
		return
	if not enabled or not Rect2(Vector2.ZERO, size).has_point(p):
		return
	var side := 1 if two and to_units(p).y < Sim.H / 2.0 else 0
	if at.has(side):
		return  # one finger a bird
	fingers[index] = side
	get_viewport().set_input_as_handled()
	_drag(index, p)
	touched.emit()


func _drag(index: int, p: Vector2) -> void:
	if not fingers.has(index):
		return
	var side: int = fingers[index]
	at[side] = to_units(p) + Vector2(0, -AHEAD if side == 0 else AHEAD)
	get_viewport().set_input_as_handled()


## Arrow keys move the near bird; the space bar holds it still. No key held: everything waits.
func keys(delta: float) -> void:
	if not has_focus() or not enabled:
		keys_held = false
		return
	var way := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	var held := way != Vector2.ZERO or Input.is_key_pressed(KEY_SPACE)
	if held != keys_held:
		keys_held = held
		touched.emit()
	if held:
		at_keys = (mallets[0] as Vector2) + way.limit_length(1.0) * KEY_SPEED * delta


func _gui_input(e: InputEvent) -> void:
	if e is InputEventKey and (e.is_action("ui_left") or e.is_action("ui_right") or e.is_action("ui_up") or e.is_action("ui_down") or e.keycode == KEY_SPACE):
		accept_event()


## A hit shows where it was and how hard, for a sixth of a second.
func spark(where: Vector2, force: float, bell: bool) -> void:
	if force > 0.1:
		sparks.append([where, force, 0.0, bell])
		if sparks.size() > 12:
			sparks.pop_front()


## Lets sparks grow old. Every one ends in nothing.
func age(delta: float) -> void:
	if sparks.is_empty():
		return
	for q in sparks:
		q[2] += delta
	sparks = sparks.filter(func(q: Array) -> bool: return q[2] < (0.42 if q[3] else 0.17))
	queue_redraw()


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if pal.is_empty():
		return
	_lamps()
	_chalk()
	if waiting and enabled:
		if not at.has(0):
			_wait_ring(0)
		if two and not at.has(1):
			_wait_ring(1)
	_draw_streak()
	_draw_puck()
	_draw_sparks()
	for s in 2:
		var d: Vector2 = puck - mallets[s]
		var ahead := Vector2(0, -1 if s == 0 else 1)
		d = d.normalized() if d.length() > 1.0 else ahead
		if d.dot(ahead) < -0.2:  # a puck behind it: it looks sideways, never backwards
			d = (d - ahead * d.dot(ahead)).normalized() if absf(d.x) > 0.01 else ahead
		if strong:
			draw_circle(to_px(mallets[s]), float(radii[s]) * unit + 2.0, pal["ring"], false, 3.0, true)
		Bird.paint(self, to_px(mallets[s]), float(radii[s]) * unit, d, dress[s], clampf(speeds[s] / 160.0, 0.0, 1.0))
	if has_focus():
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), pal["leaf"], false, 3.0)


## One lamp a goal on the right rail: yours from the middle down, the other side's from the middle up.
func _lamps() -> void:
	var gap := minf(12.0, 62.0 / to_win)
	for s in 2:
		for k in to_win:
			var y := Sim.H / 2.0 + (8.0 + k * gap) * (1.0 if s == 0 else -1.0)
			var c := to_px(Vector2(Sim.W + RAIL * 0.5, y))
			var r := unit * 1.9
			if k < goals[s]:
				draw_circle(c, r * 1.75, Color(pal["lamp_on"], 0.28), true, -1.0, true)
				draw_circle(c, r, pal["lamp_on"], true, -1.0, true)
				draw_circle(c - Vector2(r, r) * 0.25, r * 0.35, Color(1, 1, 1, 0.85), true, -1.0, true)
			else:
				draw_circle(c, r * 0.8, pal["lamp_off"], false, maxf(1.2, unit * 0.4), true)
	if flash > 0.0 and scorer >= 0:  # the goal that was scored in glows
		var half: float = float(goal_half[1 - scorer]) * unit
		var y := to_px(Vector2(0, Sim.H + RAIL * 0.5 if scorer == 1 else -RAIL * 0.5)).y
		var x := to_px(Vector2(Sim.W / 2.0, 0)).x
		draw_rect(Rect2(x - half, y - RAIL * 0.42 * unit, half * 2.0, RAIL * 0.84 * unit), Color(pal["lamp_on"], flash))


func _chalk() -> void:
	if path.size() < 2:
		return
	var ink: Color = pal["chalk"]
	for k in range(1, path.size()):
		if k % 3 == 0:
			continue  # dashes
		draw_line(to_px(path[k - 1]), to_px(path[k]), Color(ink, 0.35 + 0.6 * k / path.size()), maxf(2.0, unit * 0.8), true)
	draw_circle(to_px(path[0]), unit * 1.6, ink, false, maxf(1.5, unit * 0.6), true)


func _wait_ring(side: int) -> void:
	var c := to_px(mallets[side])
	var r := (float(radii[side]) + 4.0) * unit
	for k in 12:
		var a := TAU * k / 12.0
		draw_arc(c, r, a, a + TAU / 20.0, 6, pal["ring"], maxf(2.0, unit * 0.9), true)


func _draw_streak() -> void:
	for k in range(1, streak.size()):
		var t := 1.0 - float(k) / streak.size()
		draw_line(to_px(streak[k - 1]), to_px(streak[k]), Color(pal["puck"], 0.2 * t), Sim.PUCK * unit * 1.5 * t + 1.0, true)


## Short strokes flying apart from a hit; a bell sends out a ring.
func _draw_sparks() -> void:
	for q in sparks:
		var c := to_px(q[0])
		var t: float = q[2] / (0.42 if q[3] else 0.17)
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		if q[3]:
			draw_arc(c, (4.0 + 11.0 * out) * unit, 0, TAU, 32, Color(pal["bell"].darkened(0.25), 1.0 - t), maxf(1.5, unit * 0.9 * (1.0 - t)), true)
			continue
		var n := 5 + int(4.0 * q[1])
		for k in n:
			var d := Vector2.from_angle(TAU * k / n + 0.4)
			var near: float = (2.0 + 6.0 * out * q[1]) * unit
			draw_line(c + d * near, c + d * (near + (1.0 + 3.0 * q[1]) * (1.0 - t) * unit), Color(pal["ring"], 1.0 - t), maxf(1.5, unit * 0.7), true)


func _draw_puck() -> void:
	# A puck past the goal line drops into the slot: it is drawn lower down, so smaller.
	var deep := clampf(maxf(-puck.y, puck.y - Sim.H) / Sim.PUCK, 0.0, 1.0)
	var c := to_px(Vector2(puck.x, clampf(puck.y, -RAIL * 0.42, Sim.H + RAIL * 0.42)))
	var r := Sim.PUCK * unit * lerpf(1.0, 0.5, deep)
	draw_circle(c + Vector2(r * 0.12, r * 0.26), r, Color(0, 0.05, 0.1, 0.25), true, -1.0, true)
	draw_circle(c, r, pal["puck"], true, -1.0, true)
	draw_circle(c, r * 0.82, pal["puck_top"], true, -1.0, true)
	draw_circle(c, r * 0.62, pal["puck"], false, maxf(1.0, r * 0.07), true)
	# A little fish pressed into the lid.
	Bird.oval(self, c - Vector2(r * 0.07, 0), r * 0.33, r * 0.17, 0.0, pal["puck"])
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, 0), c + Vector2(r * 0.44, -r * 0.18), c + Vector2(r * 0.44, r * 0.18)]), pal["puck"])
	draw_circle(c - Vector2(r * 0.22, r * 0.04), r * 0.045, pal["puck_top"], true, -1.0, true)


## Everything that stands still.
class Ground extends Control:
	var view

	func _draw() -> void:
		if view.pal.is_empty():
			return
		var p: Dictionary = view.pal
		var u: float = view.unit
		var full := Rect2(Vector2.ZERO, view.dims(u))
		_round(Rect2(full.position + Vector2(0, u * 1.6), full.size), 20.0 * u, Color(0, 0.05, 0.1, 0.18))
		_round(full, 20.0 * u, p["rail"])
		_round(full.grow(-1.1 * u), 19.0 * u, p["rail_edge"])
		_round(full.grow(-1.9 * u), 18.2 * u, p["rail"])
		var top := Rect2(view.to_px(Vector2.ZERO), Vector2(Sim.W, Sim.H) * u)
		_round(top, Sim.CORNER * u, p["table"])
		var near := StyleBoxFlat.new()  # your half is a shade cooler
		near.bg_color = p["near"]
		near.corner_radius_bottom_left = int(Sim.CORNER * u)
		near.corner_radius_bottom_right = int(Sim.CORNER * u)
		near.corner_detail = 12
		draw_style_box(near, Rect2(top.position + Vector2(0, top.size.y / 2.0), Vector2(top.size.x, top.size.y / 2.0)))
		for y in range(1, 15):
			for x in range(1, 10):
				if not ((x == 1 or x == 9) and (y == 1 or y == 14)):
					draw_circle(view.to_px(Vector2(x * 10.0, y * 10.0)), maxf(0.9, u * 0.42), p["hole"], true, -1.0, true)
		_markings(p, u)
		_mouths(p, u)
		_furniture(p, u)
		for c in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:  # brass corners
			var o := Vector2(0.0 if c.x > 0 else full.size.x, 0.0 if c.y > 0 else full.size.y)
			for k in [Vector2(20, 3.2), Vector2(3.2, 20)]:
				draw_circle(o + k * c * u, u * 1.0, p["brass"], true, -1.0, true)

	func _round(r: Rect2, radius: float, c: Color) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = c
		b.set_corner_radius_all(int(radius))
		b.corner_detail = 12
		draw_style_box(b, r)

	## The middle is a rope with a wave on each side; the ring in the middle is a life belt.
	func _markings(p: Dictionary, u: float) -> void:
		var m := Sim.H / 2.0
		var belt: Vector2 = view.to_px(Vector2(Sim.W / 2.0, m))
		draw_line(view.to_px(Vector2(0, m)), view.to_px(Vector2(Sim.W, m)), p["line"], u * 1.3)
		for k in 25:
			var x := k * 4.0 + 1.0
			draw_line(view.to_px(Vector2(x, m + 0.5)), view.to_px(Vector2(x + 1.6, m - 0.5)), Color(p["table"], 0.75), maxf(1.0, u * 0.35), true)
		draw_circle(belt, 13.0 * u, p["table"], true, -1.0, true)
		draw_arc(belt, 11.0 * u, 0, TAU, 64, p["line"], u * 3.2, true)
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			draw_arc(belt, 11.0 * u, a - 0.24, a + 0.24, 10, p["table"], u * 3.4, true)
		for s in [-1.0, 1.0]:
			for row in 2:
				var wave := PackedVector2Array()
				for k in 41:
					wave.append(view.to_px(Vector2(18.0 + k * 1.6, (4.0 if s < 0 else Sim.H - 4.0) - s * (24.0 + row * 3.5) + sin(k * 0.62) * 1.1)))
				draw_polyline(wave, Color(p["sea_line"], 0.55), maxf(1.0, u * 0.5), true)

	func _mouths(p: Dictionary, u: float) -> void:
		for s in 2:
			var half: float = view.goal_half[s]
			var y0 := Sim.H if s == 0 else -RAIL + 1.6
			var r := Rect2(view.to_px(Vector2(Sim.W / 2.0 - half, y0)), Vector2(half * 2.0, RAIL - 1.6) * u)
			draw_rect(r, p["mouth"])
			for k in range(1, int(half * 2.0 / 4.0)):  # a net
				var x := r.position.x + k * 4.0 * u
				draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(p["puck_top"], 0.28), 1.0)
			draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color(p["puck_top"], 0.28), 1.0)
			var line: float = view.to_px(Vector2(0, Sim.H if s == 0 else 0.0)).y
			for x in [r.position.x, r.end.x]:
				draw_circle(Vector2(x, line), u * 1.5, p["brass"], true, -1.0, true)

	func _furniture(p: Dictionary, u: float) -> void:
		for q in view.layout.get("posts", []):
			var c: Vector2 = view.to_px(q[0])
			var r: float = q[1] * u
			draw_circle(c + Vector2(u, u * 1.8), r, Color(0, 0.05, 0.1, 0.22), true, -1.0, true)
			if q[2]:  # a bell: brass, with a rim and a clapper
				draw_circle(c, r, p["post"], true, -1.0, true)
				draw_circle(c, r * 0.88, p["bell"], true, -1.0, true)
				draw_arc(c, r * 0.58, 0, TAU, 32, p["post"], maxf(1.0, u * 0.5), true)
				draw_circle(c, r * 0.22, p["post"], true, -1.0, true)
			else:  # a mooring post with a turn of rope
				draw_circle(c, r, p["post"], true, -1.0, true)
				draw_circle(c, r * 0.72, p["post"].lightened(0.18), true, -1.0, true)
				draw_arc(c, r * 0.86, 0.3, TAU * 0.86, 28, p["table"], maxf(1.2, u * 0.7), true)
		for q in view.layout.get("bars", []):  # a breakwater: a beam with bolts
			var a: Vector2 = view.to_px(q[0])
			var b: Vector2 = view.to_px(q[1])
			var w: float = q[2] * u
			for layer in [[Vector2(u, u * 1.6), Color(0, 0.05, 0.1, 0.22), 1.0], [Vector2.ZERO, p["post"], 1.0], [Vector2.ZERO, p["post"].lightened(0.18), 0.55]]:
				draw_line(a + layer[0], b + layer[0], layer[1], w * 2.0 * layer[2], true)
				draw_circle(a + layer[0], w * layer[2], layer[1], true, -1.0, true)
				draw_circle(b + layer[0], w * layer[2], layer[1], true, -1.0, true)
			draw_circle(a, u * 0.7, p["brass"], true, -1.0, true)
			draw_circle(b, u * 0.7, p["brass"], true, -1.0, true)
