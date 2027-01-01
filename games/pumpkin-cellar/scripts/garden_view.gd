extends Control
## Draws one garden and takes the finger. Every free square is a real button, so keyboards, switches and screen
## readers can play; the picture lies behind the buttons and fills the whole width. The rules are always ahead of the
## picture: play() only shows how it came about.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Pictures = preload("res://scripts/pictures.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const MOST := 92.0  # a square is never larger, also on a tablet
const RIM := 0.62  # how much of the hedge around the garden is certain to be seen, in squares
const WALK := 0.075  # seconds for a square
const PUSH := 0.135
const LONGEST := 1.9  # longer trips go faster
const EDGE := Color("#2C1A10")

signal tapped(bit: int)
signal picked_up(bit: int)
signal let_go(box: int, bit: int)

var pal: Dictionary = {}
var garden: Dictionary = {}
var part := 0
var look_seed := 0
var boxes := 0
var man := 0
var picked := 0
var trips := {}
var ring: Array[int] = []  # squares the hint points at
var trouble := 0  # pumpkins that are stuck
var solved := false
var evening := 0.0  # 0 while playing, 1 when only the cellar shines
var still := false  # no movement
var buttons := {}  # bit -> Button
var facing := 0
var _steps: Array = []  # [[direction, pushed], ...] still to be shown
var _time := 0.0
var _speed := 1.0
var _shown_boxes := 0  # where things stand in the picture
var _shown_man := 0
var _paces := 0
var _pop := {}  # bit -> seconds since a pumpkin dropped in
var _from := 0  # the pumpkin under the finger
var _down := Vector2.ZERO
var _finger := Vector2(-1, -1)
var _halo: GradientTexture2D


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # a garden is not mirrored in Arabic or Hebrew
	clip_contents = true
	resized.connect(_place)
	_halo = GradientTexture2D.new()
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	_halo.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])


func open(new_garden: Dictionary, index: int) -> void:
	garden = new_garden
	part = Gardens.part_of(index)
	look_seed = index
	for b in buttons.values():
		remove_child(b)
		b.queue_free()
	buttons.clear()
	_pop.clear()
	_steps.clear()
	_from = 0
	_finger = Vector2(-1, -1)
	evening = 0.0
	facing = 1
	for bit in Garden.each(garden["floor"]):
		_button(bit)
	_place()


func _button(bit: int) -> void:
	var b := Button.new()
	b.name = "Square_%d" % Garden.number(bit)
	var clear := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(k, clear)
	b.add_theme_stylebox_override("focus", Look.focus_ring(Color.WHITE, 8))
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func() -> void:
		if _finger == Vector2(-1, -1):
			tapped.emit(bit))
	b.gui_input.connect(_on_finger.bind(b, bit))
	add_child(b)
	buttons[bit] = b


## A pumpkin can be pulled. Letting go on its own square is a tap, which the button reports itself.
func _on_finger(e: InputEvent, b: Button, bit: int) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_from = bit if bit & boxes and not solved else 0
			_down = b.position + e.position
			_finger = Vector2(-1, -1)
		elif _from:
			var box := _from
			var to := target_at(_finger) if _finger != Vector2(-1, -1) else 0
			var pulled := _finger != Vector2(-1, -1)
			_from = 0
			if pulled:
				let_go.emit(box, to)
				_forget_finger.call_deferred()  # the button reports its tap after this event
			queue_redraw()
	elif e is InputEventMouseMotion and _from:
		var p: Vector2 = b.position + e.position
		if _finger == Vector2(-1, -1) and p.distance_to(_down) > side() * 0.30:
			picked_up.emit(_from)
			if picked == _from:
				_finger = p
			else:
				_from = 0  # it cannot move, so it does not leave the ground
		elif _finger != Vector2(-1, -1):
			_finger = p
		queue_redraw()


func _forget_finger() -> void:
	_finger = Vector2(-1, -1)
	queue_redraw()


## The square a pulled pumpkin would go to: the one under the finger, or the nearest it can reach; its own when it
## is put back, 0 when none is near.
func target_at(p: Vector2) -> int:
	var best := 0
	var near := side() * 0.85
	for to in trips:
		var d := p.distance_to(middle(to))
		if d < near:
			near = d
			best = to
	if _from and p.distance_to(middle(_from)) < near:
		return _from
	return best


# ── places ──────────────────────────────────────────────────────────────────
func side() -> float:
	if garden.is_empty():
		return 1.0
	return maxf(1.0, floorf(minf(MOST, minf(size.x / (garden["w"] + 2.0 * _rim_x()), size.y / (garden["h"] + 2.0 * RIM)))))


## Seven squares in a row need the width for the finger, so the hedge beside them is narrower.
func _rim_x() -> float:
	return 0.26 if garden["w"] >= 7 else RIM


func origin() -> Vector2:
	return ((size - Vector2(garden["w"], garden["h"]) * side()) / 2.0).floor()


func middle(bit: int) -> Vector2:
	return origin() + (Vector2(Garden.at(bit)) + Vector2(0.5, 0.5)) * side()


func _place() -> void:
	if garden.is_empty():
		return
	var s := side()
	for bit in buttons:
		buttons[bit].position = origin() + Vector2(Garden.at(bit)) * s
		buttons[bit].size = Vector2(s, s)
	queue_redraw()


# ── what happens ────────────────────────────────────────────────────────────
## The garden as it is now, at once.
func show_now(h) -> void:
	_take(h)
	_steps.clear()
	_shown_boxes = boxes
	_shown_man = man
	evening = 1.0 if solved else 0.0
	set_process(false)
	queue_redraw()


## Only what lies over the picture has changed: dots, rings, trouble.
func show_marks(h) -> void:
	_take(h)
	queue_redraw()


## Shows a trip that the rules have already made.
func play(h, before_boxes: int, before_man: int, steps: Array) -> void:
	_take(h)
	if still or steps.is_empty():
		for s in steps:
			facing = s[0]
		show_now(h)
		return
	_shown_boxes = before_boxes
	_shown_man = before_man
	_steps = steps.duplicate()
	_time = 0.0
	evening = 0.0
	var total := 0.0
	for s in steps:
		total += PUSH if s[1] else WALK
	_speed = maxf(1.0, total / LONGEST)
	facing = _steps[0][0]
	set_process(true)
	queue_redraw()


func _take(h) -> void:
	boxes = h.boxes
	man = h.man
	picked = h.picked
	trips = h.trips
	ring = h.ring()
	trouble = Garden.stuck(garden, boxes)
	solved = h.solved


func is_moving() -> bool:
	return not _steps.is_empty()


func _process(delta: float) -> void:
	var busy := false
	if not _steps.is_empty():
		busy = true
		_time += delta * _speed
		while not _steps.is_empty():
			var need: float = PUSH if _steps[0][1] else WALK
			if _time < need:
				break
			_time -= need
			_one_step()
		if not _steps.is_empty():
			facing = _steps[0][0]
		else:
			_time = 0.0
			_shown_boxes = boxes
			_shown_man = man
	elif solved and evening < 1.0:
		evening = minf(1.0, evening + delta * 0.9)
		busy = true
	for bit in _pop.keys():
		_pop[bit] += delta
		busy = true
		if _pop[bit] > 0.34:
			_pop.erase(bit)
	if busy:
		queue_redraw()
	else:
		set_process(false)


func _one_step() -> void:
	var s: Array = _steps.pop_front()
	var to := Garden.go(_shown_man, s[0])
	if s[1]:
		var on := Garden.go(to, s[0])
		_shown_boxes = (_shown_boxes ^ to) | on
		if on & garden["goals"]:
			_pop[on] = 0.0
	_shown_man = to
	_paces += 1


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if garden.is_empty() or pal.is_empty() or size.x < 2.0:
		return
	var s := side()
	var o := origin()
	var air: Color = pal["air"].lerp(Palette.EVENING if pal["air"] == Color.WHITE else pal["air"].darkened(0.25), evening)
	_draw_floor(s, o, air)
	var goals: int = garden["goals"]
	for bit in Garden.each(goals & ~_shown_boxes):
		Pictures.draw(self, "hatch_0", middle(bit), s, air.lerp(Color.WHITE, 0.3))
	_draw_dots(s)
	_draw_things(s, o, air)
	for bit in Garden.each(goals & _shown_boxes):
		var wide := s * (2.3 + 1.5 * evening)
		draw_texture_rect(_halo, Rect2(middle(bit) - Vector2(wide, wide) / 2.0, Vector2(wide, wide)), false, Color(1.0, 0.60, 0.16, 0.10 + 0.36 * evening))
	_draw_marks(s)
	_draw_edges(s, o)


## The floor picture is 8 x 10 squares; beyond that it goes on mirrored, so there is no seam.
func _draw_floor(s: float, o: Vector2, air: Color) -> void:
	var tex := Pictures.get_one("floor_%d" % part)
	var dims := Vector2(8, 10) * s
	for j in range(-1, 2):
		for i in range(-1, 2):
			var r := Rect2(o + Vector2(i, j) * dims, dims)
			if not r.intersects(Rect2(Vector2.ZERO, size)):
				continue
			draw_texture_rect_region(tex, r, Rect2(Vector2.ZERO, tex.get_size() * Vector2(-1 if i % 2 else 1, -1 if j % 2 else 1)), air)


func _draw_things(s: float, o: Vector2, air: Color) -> void:
	var x0 := -int(ceilf(o.x / s)) - 1
	var x1: int = garden["w"] + int(ceilf(o.x / s)) + 1
	var y0 := -int(ceilf(o.y / s)) - 1
	var y1: int = garden["h"] + int(ceilf(o.y / s)) + 1
	var moving: Array = _moving_things(s)  # [y, draw]
	moving.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var ground: int = garden["floor"]
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Garden.bit_of(Vector2i(x, y)) & ground:
				continue
			var kind := absi(hash([x, y, look_seed])) % Pictures.THINGS
			var deep := _depth(x, y, ground)
			Pictures.draw(self, "thing_%d" % (part * 10 + kind), o + Vector2(x + 0.5, y + 0.5) * s, s, air.darkened(deep), 1.10)
		while not moving.is_empty() and moving[0][0] < o.y + (y + 1.45) * s:
			moving.pop_front()[1].call(air)
	for m in moving:
		m[1].call(air)


## What is farther from the garden lies in the shade, so the eye stays on the floor.
func _depth(x: int, y: int, ground: int) -> float:
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if Garden.bit_of(Vector2i(x, y) + d) & ground:
			return 0.10
	return 0.38


func _moving_things(s: float) -> Array:
	var out: Array = []
	var part_way := 0.0
	var pushing := false
	var ahead := Vector2.ZERO
	if not _steps.is_empty():
		pushing = _steps[0][1]
		part_way = clampf(_time / (PUSH if pushing else WALK), 0.0, 1.0)
		ahead = Vector2(Garden.STEP[_steps[0][0]]) * s * part_way
	var rolled := Garden.go(_shown_man, _steps[0][0]) if pushing else 0
	for bit in Garden.each(_shown_boxes):
		var at := middle(bit)
		if bit == rolled:
			at += ahead
			out.append([at.y, func(air: Color) -> void: Pictures.draw(self, Pictures.rolling(_steps[0][0], part_way), at, s, air)])
		elif bit & garden["goals"]:
			var big := 1.0 + 0.16 * sin(PI * clampf(_pop.get(bit, 1.0) / 0.34, 0.0, 1.0))
			out.append([at.y, func(air: Color) -> void: Pictures.draw(self, "home_0", at, s, air.lerp(Color.WHITE, 0.55 + 0.45 * evening), big)])
		else:
			var faint := 0.35 if bit == _from and _finger != Vector2(-1, -1) else 1.0
			var lift := Vector2(0, -0.10 * s) if bit == picked and faint == 1.0 else Vector2.ZERO
			out.append([at.y, func(air: Color) -> void: Pictures.draw(self, "rollx_0", at + lift, s, Color(air, faint))])
	var who := middle(_shown_man) + ahead
	var name := Pictures.badger(facing, int((_paces + part_way) * 2.0)) if not _steps.is_empty() else Pictures.badger(facing, 0)
	if solved and _steps.is_empty():
		name = "glad_0"
	out.append([who.y + 1.0, func(air: Color) -> void: Pictures.draw(self, name, who, s, air.lerp(Color.WHITE, 0.25 + 0.45 * evening))])
	return out


func _draw_dots(s: float) -> void:
	if not picked:
		return
	for to in trips:
		var c := middle(to)
		if to & garden["goals"]:
			draw_arc(c, s * 0.34, 0, TAU, 40, EDGE, 7.0, true)
			draw_arc(c, s * 0.34, 0, TAU, 40, Color("#FFF3DC"), 3.5, true)
		else:
			draw_circle(c, s * 0.155, EDGE, true, -1.0, true)
			draw_circle(c, s * 0.115, Color("#FFF3DC"), true, -1.0, true)


func _circle(c: Vector2, r: float, color: Color) -> void:
	draw_arc(c, r, 0, TAU, 48, EDGE, 8.0, true)
	draw_arc(c, r, 0, TAU, 48, color, 4.0, true)


func _draw_marks(s: float) -> void:
	if _steps.is_empty():
		for bit in Garden.each(trouble & boxes):  # a cross, so that it is not said by color alone
			var c := middle(bit) + Vector2(s * 0.27, -s * 0.30)
			draw_circle(c, s * 0.17, Color.WHITE, true, -1.0, true)
			draw_circle(c, s * 0.145, Color("#B3201A"), true, -1.0, true)
			for k in [Vector2(1, 1), Vector2(1, -1)]:
				draw_line(c - k * s * 0.06, c + k * s * 0.06, Color.WHITE, 2.6, true)
	if picked and _finger == Vector2(-1, -1):
		_circle(middle(picked) + Vector2(0, -0.10 * s), s * 0.50, Color("#FFF3DC"))
	for bit in ring:
		_circle(middle(bit), s * 0.49, Color("#FFD45E"))
	if _from and _finger != Vector2(-1, -1):
		var to := target_at(_finger)
		if to and to != _from:
			_circle(middle(to), s * 0.47, Color.WHITE)
		Pictures.draw(self, "rollx_0", _finger - Vector2(0, s * 0.35), s, Color(1, 1, 1, 0.95), 1.08)


## A soft shade at the top and bottom, where the picture meets the page.
func _draw_edges(s: float, _o: Vector2) -> void:
	var c := Color(pal["table"], 0.0)
	var deep := Color(pal["table"], 0.85)
	var h := minf(s * 0.45, 26.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]), PackedColorArray([deep, deep, c, c]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - h), Vector2(size.x, size.y - h), size, Vector2(0, size.y)]), PackedColorArray([c, c, deep, deep]))
