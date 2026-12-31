extends Control
## Draws one room and takes the taps. Each square is a real button, so keyboards, switches and screen readers can
## play; the picture lies behind the buttons. The light runs on from the mirror that was touched.

const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
const Art = preload("res://scripts/art.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const WALL := 17.0
const SPEED := 26.0  # squares of light in a second

signal tapped(at: Vector2i)
signal dragged(from: Vector2i, to: Vector2i)

var pal: Dictionary = {}
var room: Dictionary = {}
var part := 0
var look_seed := 0
var mirrors := {}
var legs: Array = []
var reach := 999.0  # how far the light has come
var glad := 0.0  # 0 before sunrise, 1 when everybody has their light
var ring := {}  # the hint: {"row": y} | {"column": x} | {"at": square}
var moving := false  # light runs, turns turn
var shown := {}  # square -> 0..1, how much light stands on it now
var turns := {}  # square -> the angle a mirror is drawn at
var buttons := {}
var _from := Vector2i(-1, -1)
var _finger := Vector2(-1, -1)


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # a room is not mirrored in Arabic or Hebrew
	resized.connect(_place)


## Another room: new buttons, light at once.
func open(new_room: Dictionary, index: int) -> void:
	room = new_room
	part = Rooms.part_of(index)
	look_seed = index
	for b in buttons.values():
		remove_child(b)
		b.queue_free()
	buttons.clear()
	shown.clear()
	turns.clear()
	mirrors = {}
	for y in room["h"]:
		for x in room["w"]:
			_button(Vector2i(x, y))
	_place()


func _button(at: Vector2i) -> void:
	var b := Button.new()
	b.name = "Square_%d_%d" % [at.x, at.y]
	var clear := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(k, clear)
	b.add_theme_stylebox_override("focus", Look.focus_ring(Color.WHITE, 6))
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func() -> void: tapped.emit(at))
	b.gui_input.connect(_on_finger.bind(b, at))
	add_child(b)
	buttons[at] = b


## A mirror can also be pulled to another square. Letting go on the same square is a tap, which the button itself reports.
func _on_finger(e: InputEvent, b: Button, at: Vector2i) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_from = at if mirrors.has(at) else Vector2i(-1, -1)
		else:
			var to := square_at(b.position + e.position)
			if _from != Vector2i(-1, -1) and to != _from and to != Vector2i(-1, -1):
				dragged.emit(_from, to)
			_from = Vector2i(-1, -1)
			_finger = Vector2(-1, -1)
			queue_redraw()
	elif e is InputEventMouseMotion and _from != Vector2i(-1, -1):
		var p: Vector2 = b.position + e.position
		_finger = p if square_at(p) != _from else Vector2(-1, -1)
		queue_redraw()


# ── places ──────────────────────────────────────────────────────────────────
func cell() -> float:
	if room.is_empty():
		return 0.0
	return floorf(minf((size.x - 2.0 * WALL) / room["w"], (size.y - 2.0 * WALL) / room["h"]))


## The floor, in the middle of the space there is.
func floor_rect() -> Rect2:
	var dims := Vector2(room["w"], room["h"]) * minf(cell(), 92.0)
	return Rect2(((size - dims) / 2.0).floor(), dims)


func side() -> float:
	return minf(cell(), 92.0)


func middle(at: Vector2i) -> Vector2:
	return floor_rect().position + (Vector2(at) + Vector2(0.5, 0.5)) * side()


func square_at(p: Vector2) -> Vector2i:
	var f := floor_rect()
	return Vector2i(((p - f.position) / side()).floor()) if f.has_point(p) else Vector2i(-1, -1)


func _place() -> void:
	if room.is_empty():
		return
	var s := side()
	for at in buttons:
		buttons[at].position = floor_rect().position + Vector2(at) * s
		buttons[at].size = Vector2(s, s)
	queue_redraw()


# ── the light ───────────────────────────────────────────────────────────────
## Shows the room as it is. `from`: the square that was touched; the light before it stays, the rest runs on.
func show_state(now: Dictionary, way: Dictionary, done: bool, hint: Dictionary, moves: bool, from := Vector2i(-1, -1)) -> void:
	moving = moves
	var before := legs
	legs = way["legs"]
	ring = hint
	for at in now:
		if not turns.has(at) or not moves:
			turns[at] = Art.turn_of(now[at])
	for at in turns.keys():
		if not now.has(at):
			turns.erase(at)
	mirrors = now.duplicate()
	if not moves:
		reach = 999.0
		glad = 1.0 if done else 0.0
		shown.clear()
		for leg in legs:
			shown[leg[0]] = 1.0
	elif before != legs:
		reach = 0.0
		for leg in legs:
			if leg[0] == from:
				reach = float(leg[2])
				break
	_done = done
	set_process(moves)
	queue_redraw()


var _done := false


func _process(delta: float) -> void:
	var busy := false
	if reach < longest() + 1.0:
		reach += SPEED * delta
		busy = true
	var target := 1.0 if _done and reach >= longest() else 0.0
	if not is_equal_approx(glad, target):
		glad = move_toward(glad, target, delta * (0.9 if target > 0.0 else 4.0))
		busy = true
	var lit := {}
	for leg in legs:
		if leg[2] <= reach:
			lit[leg[0]] = true
	for at in lit:
		if shown.get(at, 0.0) < 1.0:
			shown[at] = move_toward(shown.get(at, 0.0), 1.0, delta * 5.0)
			busy = true
	for at in shown.keys():
		if not lit.has(at):
			shown[at] = move_toward(shown[at], 0.0, delta * 7.0)
			if shown[at] <= 0.0:
				shown.erase(at)
			busy = true
	for at in mirrors:
		var to := Art.turn_of(mirrors[at])
		if absf(angle_difference(turns[at], to)) > 0.01:
			turns[at] = lerp_angle(turns[at], to, minf(1.0, delta * 18.0))
			busy = true
		else:
			turns[at] = to
	if busy:
		queue_redraw()
	else:
		set_process(false)


func longest() -> float:
	var far := 0.0
	for leg in legs:
		far = maxf(far, float(leg[2]))
	return far


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if room.is_empty() or pal.is_empty() or cell() <= 0.0:
		return
	_draw_house()
	for k in 6:  # a soft edge
		_draw_beams(0.74 - 0.08 * k, Color(pal["glow"], 0.115))
	_draw_beams(0.18, Color(pal["beam"], 0.96))
	_draw_hint_row()
	for y in room["h"]:
		for x in room["w"]:
			_draw_thing(Vector2i(x, y))
	for y in room["h"]:
		for x in room["w"]:
			_draw_mirror(Vector2i(x, y))
	_draw_hint_square()
	if _finger != Vector2(-1, -1) and mirrors.has(_from):
		Art.mirror(self, _finger - Vector2(0, side() * 0.5), side(), Art.turn_of(mirrors[_from]), false, 0.9)


func _is_night() -> bool:
	return pal["ground"].get_luminance() < 0.3


func _draw_house() -> void:
	var f := floor_rect()
	var s := side()
	var wall := StyleBoxFlat.new()
	wall.bg_color = pal["wall"]
	wall.set_corner_radius_all(10)
	wall.border_color = Art.EDGE
	wall.set_border_width_all(2)
	wall.shadow_color = Color(0.1, 0.03, 0.1, 0.22)
	wall.shadow_size = 6
	wall.shadow_offset = Vector2(0, 4)
	draw_style_box(wall, f.grow(WALL - 2.0))
	for y in room["h"]:
		for x in room["w"]:
			var r := Rect2(f.position + Vector2(x, y) * s, Vector2(s, s))
			var c := Palette.floor_of(part, (x + y) % 2 == 1, _is_night())
			c = c.lerp(c.lightened(0.42).lerp(pal["dawn"], 0.66), glad)  # each floor keeps a little of its own colour
			draw_rect(r, c)
			_draw_floor_mark(r, c)
	draw_rect(Rect2(f.position, Vector2(f.size.x, 7)), Color(0.05, 0.02, 0.1, 0.25))  # the wall throws a shadow
	draw_rect(f, Art.EDGE, false, 2.0)
	for w in room["sun"]:
		_draw_window(Vector2i(w[0], w[1]), int(w[2]))


## Every room of the house has a floor of its own.
func _draw_floor_mark(r: Rect2, c: Color) -> void:
	var ink := c.lightened(0.09)
	var s := r.size.x
	match part:
		0:
			draw_rect(r.grow(-s * 0.06), ink, false, 1.0)
		1:
			var m := r.get_center()
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -0.16) * s, m + Vector2(0.16, 0) * s, m + Vector2(0, 0.16) * s, m + Vector2(-0.16, 0) * s]), ink)
		2, 5:
			for k in 3:
				var y := r.position.y + s * (k + 1) / 3.0
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), c.darkened(0.16), 1.5)
			var x := r.position.x + s * (0.3 if int(r.position.y / s) % 2 == 0 else 0.7)
			draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + s / 3.0), c.darkened(0.16), 1.5)
		3:
			for p in [Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
				draw_circle(r.position + p * s, s * 0.045, ink, true, -1.0, true)
		4:
			for k in 2:
				draw_line(r.position + Vector2(s * (k + 0.5) / 2.0 + s * 0.25, 0), r.position + Vector2(s * (k + 0.5) / 2.0 + s * 0.25, s), c.darkened(0.14), 1.5)


func _draw_window(at: Vector2i, dir: int) -> void:
	var out := -Vector2(Room.STEP[dir])
	var along := out.orthogonal().abs()
	var s := side()
	var c := middle(at) + out * (s * 0.5 + (WALL - 2.0) * 0.5)
	var half := along * s * 0.40 + out.abs() * (WALL - 2.0) * 0.5
	var r := Rect2(c - half, half * 2.0)
	draw_rect(r.grow(2.5), Art.EDGE)
	draw_rect(r, pal["sky"])
	var mid := along * s * 0.40
	for k in [-0.34, 0.34]:
		draw_line(c + mid * k - out * WALL * 0.45, c + mid * k + out * WALL * 0.45, Art.EDGE, 2.0)
	# The way in, so that one sees where the light comes from even when it is turned at once.
	draw_line(middle(at) + out * s * 0.5, middle(at) + out * s * 0.40, pal["sky"], s * 0.17)


## One pass over the light in one width: from the edge where it comes in to the middle, and out again.
func _draw_beams(wide: float, color: Color) -> void:
	var s := side()
	for leg in legs:
		var far: float = reach - leg[2]
		if far <= -0.5:
			continue
		var at: Vector2i = leg[0]
		var m := middle(at)
		var into := Vector2(Room.STEP[leg[1]]) * s * 0.5
		var a := clampf((far + 0.5) * 2.0, 0.0, 1.0)
		draw_line(m - into, m - into * (1.0 - a), color, s * wide)
		var out := clampf(far * 2.0, 0.0, 1.0)
		if out <= 0.0:
			continue
		var what := Room.letter(room, at)
		var ways := Room.ways_out(what, leg[1], int(mirrors.get(at, 0)))
		for d in ways:
			draw_line(m, m + Vector2(Room.STEP[d]) * s * 0.5 * out, color, s * wide)
		if ways != [leg[1]]:
			draw_circle(m, s * wide * 0.5, color, true, -1.0, true)


func _draw_thing(at: Vector2i) -> void:
	var lit := maxf(shown.get(at, 0.0), glad * 0.75)
	var c := middle(at)
	var s := side()
	var kind := absi(hash([at, look_seed]))
	match Room.letter(room, at):
		"#":
			Art.furniture(self, c, s, kind, maxf(lit, glad * 0.75))
		"C":
			_warm(at)
			var cats := Room.squares(room, ["C"])
			Art.cat(self, c, s, shown.get(at, 0.0), at != cats[0])
		"F":
			_warm(at)
			Art.flowers(self, c, s, shown.get(at, 0.0), kind)
		"B":
			Art.baby(self, c, s, shown.get(at, 0.0))
			if shown.get(at, 0.0) > 0.5:
				draw_arc(c, s * 0.46, 0, TAU, 40, Color.WHITE, s * 0.09, true)
				draw_arc(c, s * 0.46, 0, TAU, 40, Color("#C22F22"), s * 0.055, true)


func _warm(at: Vector2i) -> void:
	var lit: float = shown.get(at, 0.0)
	if lit > 0.0:
		for k in 3:
			draw_circle(middle(at), side() * (0.36 + 0.06 * k), Color(pal["glow"], 0.20 * lit), true, -1.0, true)


func _draw_mirror(at: Vector2i) -> void:
	var c := middle(at)
	var s := side()
	match Room.letter(room, at):
		"/":
			Art.mirror(self, c, s, Art.turn_of(Room.SLASH), true)
		"\\":
			Art.mirror(self, c, s, Art.turn_of(Room.BACK), true)
		"s":
			Art.glass(self, c, s, Art.turn_of(Room.SLASH))
		"z":
			Art.glass(self, c, s, Art.turn_of(Room.BACK))
		".":
			if mirrors.has(at):
				Art.mirror(self, c, s, turns.get(at, Art.turn_of(mirrors[at])), false, 0.35 if at == _from and _finger != Vector2(-1, -1) else 1.0)


func _dashes(r: Rect2) -> void:
	for w in [[5.0, Art.EDGE], [2.5, Color.WHITE]]:
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for i in 4:
			draw_dashed_line(corners[i], corners[i + 1], w[1], w[0], 9.0, true, true)


func _draw_hint_row() -> void:
	var f := floor_rect()
	var s := side()
	if ring.has("row"):
		draw_rect(Rect2(f.position + Vector2(0, ring["row"] * s), Vector2(f.size.x, s)), Color(1, 1, 1, 0.16))
		_dashes(Rect2(f.position + Vector2(0, ring["row"] * s), Vector2(f.size.x, s)).grow(-3.0))
	elif ring.has("column"):
		draw_rect(Rect2(f.position + Vector2(ring["column"] * s, 0), Vector2(s, f.size.y)), Color(1, 1, 1, 0.16))
		_dashes(Rect2(f.position + Vector2(ring["column"] * s, 0), Vector2(s, f.size.y)).grow(-3.0))


func _draw_hint_square() -> void:
	if ring.has("at"):
		var c := middle(ring["at"])
		var s := side()
		draw_arc(c, s * 0.46, 0, TAU, 40, Art.EDGE, 6.0, true)
		draw_arc(c, s * 0.46, 0, TAU, 40, Color.WHITE, 3.0, true)
