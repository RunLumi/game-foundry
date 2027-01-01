extends Control
## Draws one board and takes the taps. Each square is a real button, so keyboards, switches and screen readers
## can play; the picture lies behind the buttons. A finger pulled across squares lays paper as it goes.

const Board = preload("res://scripts/board.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")

const FRAME := 12.0
const MOST := 92.0  # a square is never larger
const TURN := 0.9  # seconds for the half turn at the end

signal tapped(at: Vector2i)
signal stroked(pin: int, at: Vector2i)
signal stroke_began(at: Vector2i)

var pal: Dictionary = {}
var board: Dictionary = {}
var look_seed := 0
var own := {}
var chosen := -1
var astray := {}  # squares that have come away from their pin
var ring := {}  # the hint: {"at": square} and/or {"pin": pin}
var grown := {}  # square -> 0..1, paper that is just being laid
var link: Array = []  # [square, square, 0..1]: the two squares that were laid together
var angle := 0.0  # the half turn at the end
var buttons := {}
var _stroke := -2  # the pin a finger is laying paper for; -2 when no finger is down
var _last := Vector2i(-1, -1)
var _moved := false


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # a board is not mirrored in Arabic or Hebrew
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
	link = []
	angle = 0.0
	own = {}
	_stroke = -2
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


## A finger that goes down on a square and moves on lays paper on every square it enters: for the paper it
## started on, or for the chosen pin when it started on bare cork. Letting go on the same square is a tap.
func _on_finger(e: InputEvent, b: Button, at: Vector2i) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_stroke = own.get(at, chosen)
			_last = at
			_moved = false
		else:
			_stroke = -2
			set_deferred("_moved", false)  # after the button has said "pressed", so keys and switches work again
	elif e is InputEventMouseMotion and _stroke != -2:
		var to := square_at(b.position + e.position)
		if to == Vector2i(-1, -1) or to == _last:
			return
		if not _moved:
			_moved = true
			stroke_began.emit(at)
			if _stroke >= 0 and not own.has(at):
				stroked.emit(_stroke, at)
		_last = to
		if _stroke >= 0:
			stroked.emit(_stroke, to)


# ── places ──────────────────────────────────────────────────────────────────
func side() -> float:
	if board.is_empty():
		return 0.0
	return minf(MOST, floorf(minf((size.x - 2.0 * FRAME) / board["w"], (size.y - 2.0 * FRAME) / board["h"])))


## The cork, in the middle of the space there is.
func cork_rect() -> Rect2:
	var dims := Vector2(board["w"], board["h"]) * side()
	return Rect2(((size - dims) / 2.0).floor(), dims)


func middle(at: Vector2i) -> Vector2:
	return cork_rect().position + (Vector2(at) + Vector2(0.5, 0.5)) * side()


func pin_at(pin: int) -> Vector2:
	return cork_rect().position + Vector2(board["pins"][pin]) * side() * 0.5


func square_at(p: Vector2) -> Vector2i:
	var f := cork_rect()
	return Vector2i(((p - f.position) / side()).floor()) if f.has_point(p) else Vector2i(-1, -1)


func _place() -> void:
	if board.is_empty():
		return
	var s := side()
	for at in buttons:
		buttons[at].position = cork_rect().position + Vector2(at) * s
		buttons[at].size = Vector2(s, s)
	queue_redraw()


# ── state ───────────────────────────────────────────────────────────────────
## Shows the board as it is. With `moves`, new paper grows in and a finished board makes its half turn.
func show_state(now: Dictionary, pin: int, stray: Dictionary, done: bool, hint: Dictionary, moves: bool, at := Vector2i(-1, -1)) -> void:
	var was_done := angle > 0.0
	link = []
	if moves:
		for sq in now:
			if own.get(sq, -1) != now[sq]:
				grown[sq] = 0.0
		if at != Vector2i(-1, -1) and now.has(at) and not board["home"].has(at):
			link = [at, Board.twin(board, now[at], at), 1.0]
		if done and not was_done:
			angle = 0.001
	else:
		grown.clear()
		angle = 0.0
	if not done:
		angle = 0.0
	own = now.duplicate()
	chosen = pin
	astray = stray
	ring = hint
	set_process(moves)
	queue_redraw()


func _process(delta: float) -> void:
	var busy := false
	for sq in grown.keys():
		grown[sq] = move_toward(grown[sq], 1.0, delta * 7.0)
		if grown[sq] >= 1.0:
			grown.erase(sq)
		busy = true
	if not link.is_empty():
		link[2] = move_toward(link[2], 0.0, delta * 1.6)
		if link[2] <= 0.0:
			link = []
		busy = true
	if angle > 0.0 and grown.is_empty():
		angle += PI * delta / TURN
		if angle >= PI:
			angle = 0.0
			set_process(false)
			queue_redraw()
			return
		busy = true
	elif angle > 0.0:
		busy = true
	if busy:
		queue_redraw()
	else:
		set_process(false)


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if board.is_empty() or pal.is_empty() or side() <= 0.0:
		return
	var f := cork_rect()
	var s := side()
	var frame := StyleBoxFlat.new()
	frame.bg_color = pal["frame"]
	frame.set_corner_radius_all(8)
	frame.border_color = Art.EDGE
	frame.set_border_width_all(2)
	frame.shadow_color = Color(0, 0, 0, 0.22)
	frame.shadow_size = 6
	frame.shadow_offset = Vector2(0, 4)
	draw_style_box(frame, f.grow(FRAME - 2.0))
	Art.cork(self, f, pal["cork"], pal["grain"], look_seed)
	for x in range(1, board["w"]):
		draw_line(f.position + Vector2(x * s, 0), f.position + Vector2(x * s, f.size.y), Color(Art.EDGE, 0.20), 1.0)
	for y in range(1, board["h"]):
		draw_line(f.position + Vector2(0, y * s), f.position + Vector2(f.size.x, y * s), Color(Art.EDGE, 0.20), 1.0)
	draw_rect(Rect2(f.position, Vector2(f.size.x, 5)), Color(0, 0, 0, 0.16))  # the frame throws a shadow
	draw_rect(f, Art.EDGE, false, 2.0)
	var turned := angle > 0.0 and grown.is_empty()
	for pin in board["pins"].size():
		if pin != chosen:
			_draw_paper(pin, turned)
	if chosen >= 0:
		_draw_paper(chosen, turned)
	draw_set_transform(Vector2.ZERO)
	if not link.is_empty():
		draw_line(middle(link[0]), middle(link[1]), Color(1, 1, 1, 0.75 * link[2]), 3.0, true)
	for pin in board["pins"].size():
		Art.pin(self, pin_at(pin), maxf(6.0, s * 0.15), pal["pin"], pin == chosen)
	if ring.has("at"):
		Art.ring(self, middle(ring["at"]), s * 0.42)
	if ring.has("pin"):
		Art.ring(self, pin_at(ring["pin"]), s * 0.36)


## One pin's paper: its squares, a shadow under them and a dark edge wherever another paper or cork begins.
func _draw_paper(pin: int, turned: bool) -> void:
	var s := side()
	var c := pin_at(pin)
	var eased := 0.5 - 0.5 * cos(angle)  # starts and lands gently
	draw_set_transform(c, PI * eased if turned else 0.0)
	var fill: Color = pal["papers"][board["tint"][pin]]
	var mine: Array = []
	for sq in own:
		if own[sq] == pin:
			mine.append(sq)
	for sq in mine:
		draw_rect(_square(sq, c, s, 1.0).grow(1.0), Color(0, 0, 0, 0.20))  # a little shadow
	for sq in mine:
		var r := _square(sq, c, s, grown.get(sq, 1.0))
		draw_rect(r, fill.lightened(0.35) if pin == chosen else fill)
		if astray.has(sq):
			Art.hatch(self, r, Color(Art.EDGE, 0.72))
	var wide := 4.0 if pin == chosen else 2.5
	for sq in mine:
		var r := _square(sq, c, s, 1.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			# STEP goes right, down, left, up; the sides of the square in the same order.
			if own.get(sq + Board.STEP[k], -1) != pin:
				var a: Vector2 = corners[[1, 3, 0, 0][k]]
				var b: Vector2 = corners[[2, 2, 3, 1][k]]
				draw_line(a, b, Art.EDGE, wide, true)


## A square as seen from the pin, so that the paper can turn round it.
func _square(at: Vector2i, c: Vector2, s: float, k: float) -> Rect2:
	var r := Rect2(cork_rect().position + Vector2(at) * s - c, Vector2(s, s))
	return r.grow(-s * 0.5 * (1.0 - k) * 0.6)
