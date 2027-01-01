extends Control
## Draws one floor plan and takes the taps. Each square is a real button, so keyboards, switches and screen
## readers can play; the picture lies behind the buttons. A finger pulled across squares goes on doing what
## it did on the first one.

const Board = preload("res://scripts/board.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")

const FRAME := 12.0
const MOST := 92.0  # a square is never larger
const FALL := 0.9  # seconds for the feather at the end

signal tapped(at: Vector2i)
signal stroked(at: Vector2i)
signal stroke_began(at: Vector2i)

var pal: Dictionary = {}
var font: Font
var board: Dictionary = {}
var look_seed := 0
var own := {}
var winds: Array = []  # each a straight line of squares
var shut := {}  # squares of floor that are cut off
var over: Array = []  # rooms with more screens than their number
var plain := {}  # squares the game itself shows as open
var ring := {}  # the hint: {"at": square}, {"room": r}, {"line": [squares]}
var grown := {}  # square -> 0..1, a screen that is just being stood up
var fall := 0.0  # 0: no feather; 0..1 falling; 1 lying
var breeze := false  # the wind drifts (not in tests, not with reduced motion)
var buttons := {}
var _phase := 0.0
var _down := false
var _last := Vector2i(-1, -1)
var _moved := false


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # a plan is not mirrored in Arabic or Hebrew
	resized.connect(_place)
	set_process(false)


## Another board: new buttons.
func open(new_board: Dictionary, index: int) -> void:
	board = new_board
	look_seed = index
	for b in buttons.values():
		remove_child(b)
		b.queue_free()
	buttons.clear()
	grown.clear()
	fall = 0.0
	own = {}
	winds = []
	_down = false
	_moved = false
	for y in board["h"]:
		for x in board["w"]:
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
	b.pressed.connect(func() -> void:
		if not _moved:
			tapped.emit(at))
	b.gui_input.connect(_on_finger.bind(b, at))
	add_child(b)
	buttons[at] = b


## A finger that goes down on a square and moves on: the first square gets what a tap would give it, and
## every square it enters after that gets the same. Letting go on the same square is a tap.
func _on_finger(e: InputEvent, b: Button, at: Vector2i) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_last = at
			_moved = false
		else:
			_down = false
			set_deferred("_moved", false)  # after the button has said "pressed", so keys and switches work again
	elif e is InputEventMouseMotion and _down:
		var to := square_at(b.position + e.position)
		if to == Vector2i(-1, -1) or to == _last:
			return
		if not _moved:
			_moved = true
			stroke_began.emit(at)
		_last = to
		stroked.emit(to)


# ── places ──────────────────────────────────────────────────────────────────
func side() -> float:
	if board.is_empty():
		return 0.0
	return minf(MOST, floorf(minf((size.x - 2.0 * FRAME) / board["w"], (size.y - 2.0 * FRAME) / board["h"])))


## The plan, in the middle of the space there is.
func plan_rect() -> Rect2:
	var dims := Vector2(board["w"], board["h"]) * side()
	return Rect2(((size - dims) / 2.0).floor(), dims)


func middle(at: Vector2i) -> Vector2:
	return plan_rect().position + (Vector2(at) + Vector2(0.5, 0.5)) * side()


func square_rect(at: Vector2i) -> Rect2:
	return Rect2(plan_rect().position + Vector2(at) * side(), Vector2(side(), side()))


func room_rect(r: int) -> Rect2:
	var at: Rect2i = board["rooms"][r]["at"]
	return Rect2(plan_rect().position + Vector2(at.position) * side(), Vector2(at.size) * side())


func square_at(p: Vector2) -> Vector2i:
	var f := plan_rect()
	return Vector2i(((p - f.position) / side()).floor()) if f.has_point(p) else Vector2i(-1, -1)


func _place() -> void:
	if board.is_empty():
		return
	var s := side()
	for at in buttons:
		buttons[at].position = plan_rect().position + Vector2(at) * s
		buttons[at].size = Vector2(s, s)
	queue_redraw()


## Where the feather comes to lie: the open square nearest the middle that carries no number.
func rest_square() -> Vector2i:
	var best := Vector2i(-1, -1)
	var near := INF
	var c := Vector2(board["w"], board["h"]) / 2.0 - Vector2(0.5, 0.5)
	for at in buttons:
		var room: Dictionary = board["rooms"][board["room"][at]]
		if own.get(at, 0) == Board.SCREEN or (room["n"] >= 0 and room["at"].position == at):
			continue
		var d := Vector2(at).distance_squared_to(c)
		if d < near:
			near = d
			best = at
	return best


# ── state ───────────────────────────────────────────────────────────────────
## Shows the board as it is. With `moves`, a new screen grows in and a finished board lets its feather fall.
func show_state(now: Dictionary, state: Dictionary, done: bool, hint: Dictionary, moves: bool) -> void:
	if moves:
		for sq in now:
			if now[sq] == Board.SCREEN and own.get(sq, 0) != Board.SCREEN:
				grown[sq] = 0.0
		if done and fall <= 0.0:
			fall = 0.001
	else:
		grown.clear()
		fall = 1.0 if done else 0.0
	if not done:
		fall = 0.0
	own = now.duplicate()
	winds = state["winds"]
	shut = state["shut"]
	over = state["over"]
	plain = state["plain"]
	ring = hint
	set_process(moves or (breeze and not winds.is_empty()))
	queue_redraw()


func _process(delta: float) -> void:
	var busy := false
	for sq in grown.keys():
		grown[sq] = move_toward(grown[sq], 1.0, delta * 7.0)
		if grown[sq] >= 1.0:
			grown.erase(sq)
		busy = true
	if fall > 0.0 and fall < 1.0:
		fall = minf(1.0, fall + delta / FALL)
		busy = true
	if breeze and not winds.is_empty():
		_phase = fmod(_phase + delta * 2.2, TAU)
		busy = true
	if busy:
		queue_redraw()
	else:
		set_process(false)


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if board.is_empty() or pal.is_empty() or side() <= 0.0:
		return
	var f := plan_rect()
	var s := side()
	var frame := StyleBoxFlat.new()
	frame.bg_color = pal["frame"]
	frame.set_corner_radius_all(6)
	frame.border_color = Art.EDGE
	frame.set_border_width_all(2)
	frame.shadow_color = Color(0, 0, 0, 0.22)
	frame.shadow_size = 6
	frame.shadow_offset = Vector2(0, 4)
	draw_style_box(frame, f.grow(FRAME - 2.0))
	for r in board["rooms"].size():
		Art.boards(self, room_rect(r), pal["floor"] if (r + look_seed) % 2 == 0 else pal["floor2"], r % 2 == 0, s / 3.0)
	for at in buttons:
		if shut.has(at):
			Art.hatch(self, square_rect(at), Color(pal["mark"], 0.9))
	# thin lines between squares, thick walls between rooms
	for y in board["h"]:
		for x in board["w"]:
			var at := Vector2i(x, y)
			var r := square_rect(at)
			if x + 1 < board["w"]:
				var wall: bool = board["room"][at] != board["room"][at + Vector2i(1, 0)]
				draw_line(Vector2(r.end.x, r.position.y), r.end, pal["wall"] if wall else Color(pal["wall"], 0.22), 4.0 if wall else 1.0)
			if y + 1 < board["h"]:
				var wall2: bool = board["room"][at] != board["room"][at + Vector2i(0, 1)]
				draw_line(Vector2(r.position.x, r.end.y), r.end, pal["wall"] if wall2 else Color(pal["wall"], 0.22), 4.0 if wall2 else 1.0)
	draw_rect(f, pal["wall"], false, 4.0)
	for line in winds:
		var a := middle(line[0])
		var b := middle(line[line.size() - 1])
		var dir := (b - a).normalized()
		var off := Vector2(-dir.y, dir.x).abs() * s * 0.16  # below or right of the middle, clear of the numbers
		Art.wind(self, a - dir * s * 0.30 + off, b + dir * s * 0.12 + off, pal["wind"], pal["wind_edge"], _phase, maxf(2.0, s * 0.045))
	for at in buttons:
		var what: int = own.get(at, 0)
		var numbered := _numbered(at)
		var c := middle(at) + (Vector2(s, s) * 0.14 if numbered else Vector2.ZERO)
		if what == Board.SCREEN:
			Art.screen(self, square_rect(at), pal["screen"], pal["lattice"], grown.get(at, 1.0))
		elif what == Board.MARK:
			Art.dot(self, c, s * 0.16, pal["ink"], true)
		elif plain.has(at) and fall <= 0.0:
			Art.dot(self, c, s * 0.16, pal["ink"], false)
	for r in board["rooms"].size():
		_draw_number(r, s)
	if ring.has("room"):
		Art.band(self, room_rect(ring["room"]).grow(-2.0))
	if ring.has("line"):
		var line: Array = ring["line"]
		Art.band(self, square_rect(line[0]).merge(square_rect(line[line.size() - 1])).grow(-s * 0.16))
	if ring.has("at"):
		Art.ring(self, middle(ring["at"]), s * 0.42)
	if fall > 0.0:
		var at := rest_square()
		if at.x >= 0:
			var k := 0.5 - 0.5 * cos(fall * PI)
			var c := middle(at) + Vector2(sin(fall * 9.0) * s * 0.5 * (1.0 - k), -(1.0 - k) * (middle(at).y - f.position.y + s))
			Art.feather(self, c, s * 0.30, -0.5 + (1.0 - k) * 1.4)


func _numbered(at: Vector2i) -> bool:
	var room: Dictionary = board["rooms"][board["room"][at]]
	return room["n"] >= 0 and room["at"].position == at


## A room's number in its first square: on a small plate, ringed when the room holds it, crossed under when
## it holds too many.
func _draw_number(r: int, s: float) -> void:
	var room: Dictionary = board["rooms"][r]
	if room["n"] < 0 or font == null:
		return
	var at: Vector2i = room["at"].position
	var px := int(clampf(s * 0.40, 16.0, 30.0))
	var c := square_rect(at).position + Vector2(s, s) * 0.30
	var rad := px * 0.62
	var has := Board.screens_in(board, own, r)
	var on_screen: bool = own.get(at, 0) == Board.SCREEN
	var ink: Color = pal["lattice"] if on_screen else pal["ink"]
	if has == room["n"]:  # a full room: the number on a dark disc
		draw_circle(c, rad, pal["ink"], true, -1.0, true)
		if on_screen:
			draw_arc(c, rad, 0, TAU, 28, pal["lattice"], 2.0, true)
		ink = pal["floor"]
	elif on_screen:
		draw_circle(c, rad, pal["screen"], true, -1.0, true)
	if has > room["n"]:
		ink = pal["lattice"] if on_screen else pal["mark"]
		draw_line(c + Vector2(-rad, rad), c + Vector2(rad, rad), ink, 3.0, true)
	var text := str(room["n"])
	var dims := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(font, c + Vector2(-dims.x / 2.0, font.get_ascent(px) - font.get_height(px) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
