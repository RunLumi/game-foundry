extends Control
## The window onto the board. A board that fits is shown whole and still. One that is larger than
## the window keeps its squares at finger size and moves under the finger: drag to move, pinch (or
## a trackpad) to change the size of the squares, and a map of the whole board on one key.
##
## A press only becomes a move after DRAG_START points, and then the square under the finger takes
## neither the tap nor the hold, so moving the board can never dig a mine.

const Pal = preload("res://scripts/palette.gd")

const DRAG_START := 12.0
const FRICTION := 5.0          # how fast a thrown board comes to rest
const FASTEST := 2600.0        # points a second
const GLIDE := 0.22            # seconds, for moves the game makes itself

var board = null               # board.gd
var field: Control = null      # holds the frame and the squares; moves inside this window
var edges: Control = null      # arrows on the sides where the board goes on
var blocked := Callable()      # true while a sheet lies over the board
var still := false             # reduced motion or tests: every move is immediate

var _down := false
var _dragging := false
var _from := Vector2.ZERO
var _speed := Vector2.ZERO
var _last_ms := 0
var _touches := {}
var _tween: Tween = null


func _init() -> void:
	field = Control.new()
	field.name = "Field"
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	edges = Control.new()
	edges.name = "Edges"
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edges.draw.connect(_draw_edges)
	add_child(edges)
	set_process(false)


## How far the board can go: the lowest position of the field (its highest is 0), 0 where it fits.
func _reach() -> Vector2:
	return Vector2(minf(0.0, size.x - field.size.x), minf(0.0, size.y - field.size.y))


func can_move() -> bool:
	return _reach() != Vector2.ZERO


## Puts the field at `to`, kept inside its limits; a side that fits is centred.
func place(to: Vector2) -> void:
	var low := _reach()
	field.position = Vector2(
		clampf(to.x, low.x, 0.0) if low.x < 0.0 else floorf((size.x - field.size.x) / 2.0),
		clampf(to.y, low.y, 0.0) if low.y < 0.0 else floorf((size.y - field.size.y) / 2.0))
	edges.queue_redraw()


func halt() -> void:
	_speed = Vector2.ZERO
	set_process(false)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


## True while the board moves by itself: thrown, or on its way to a square the game shows.
func is_moving() -> bool:
	return is_processing() or (_tween != null and _tween.is_running())


func glide(to: Vector2) -> void:
	halt()
	if still or not is_inside_tree():
		place(to)
		return
	_tween = create_tween()
	_tween.tween_method(place, field.position, to, GLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Moves as little as needed to show `r` (in the field's own coordinates) with room around it.
func show_rect(r: Rect2, room: float) -> void:
	var to := field.position
	for axis in 2:
		var lo := r.position[axis] - room
		var hi := r.end[axis] + room
		if to[axis] + lo < 0.0:
			to[axis] = -lo
		elif to[axis] + hi > size[axis]:
			to[axis] = size[axis] - hi
	glide(to)


func centre_on(p: Vector2) -> void:
	glide(size / 2.0 - p)


func is_dragging() -> bool:
	return _dragging


## True while a finger or the mouse button is down on the board.
func is_pressed() -> bool:
	return _down


# ── input ───────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if board == null or not is_visible_in_tree():
		return
	if blocked.is_valid() and blocked.call():
		_let_go()
		return
	var e := make_input_local(event)
	if e is InputEventScreenTouch:
		_on_touch(e)
	elif e is InputEventScreenDrag:
		_on_pinch(e)
	elif e is InputEventMouseButton:
		_on_button(e)
	elif e is InputEventMouseMotion:
		_on_motion(e)
	elif e is InputEventMagnifyGesture and _inside(e.position):
		board.zoom_by(e.factor, e.position)
		accept()
	elif e is InputEventPanGesture and _inside(e.position) and can_move():
		halt()
		place(field.position - e.delta * 14.0)
		accept()


func accept() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _inside(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(p)


func _let_go() -> void:
	_down = false
	_dragging = false
	_touches.clear()


func _on_button(e: InputEventMouseButton) -> void:
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed and _inside(e.position) and can_move():
			var by := 48.0 * (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			halt()
			place(field.position + (Vector2(by, 0) if e.shift_pressed else Vector2(0, by)))
			accept()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		if _inside(e.position):
			# A finger that stops a moving board means the board, not the square that slides under it.
			if is_moving():
				accept()
			halt()
			_down = true
			_dragging = false
			_from = e.position
			_last_ms = Time.get_ticks_msec()
	elif _down:
		# The release goes on to the square; a square whose press was cancelled ignores it.
		if _dragging and not still and Time.get_ticks_msec() - _last_ms < 80:
			set_process(_speed.length() > 60.0)
		_down = false
		_dragging = false


func _on_motion(e: InputEventMouseMotion) -> void:
	if not _down or _touches.size() > 1 or not can_move():
		return
	if not _dragging:
		if e.position.distance_to(_from) < DRAG_START:
			return
		_dragging = true
		board.cancel_press()
		_speed = Vector2.ZERO
	else:
		var now := Time.get_ticks_msec()
		var dt := maxf(0.004, (now - _last_ms) / 1000.0)
		_speed = _speed.lerp((e.relative / dt).limit_length(FASTEST), 0.4)
		_last_ms = now
	place(field.position + e.relative)
	accept()


func _on_touch(e: InputEventScreenTouch) -> void:
	if not e.pressed:
		if _touches.size() == 2:
			board.pinch_done()
		_touches.erase(e.index)
		return
	# On a board that fits, a second finger or a resting palm is nobody's business.
	if not _inside(e.position) or not board.large:
		return
	_touches[e.index] = e.position
	if _touches.size() == 2:
		halt()
		board.cancel_press()


func _on_pinch(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	var before: Vector2 = _touches[e.index]
	_touches[e.index] = e.position
	if _touches.size() != 2:
		return
	var other := Vector2.ZERO
	for k in _touches:
		if k != e.index:
			other = _touches[k]
	board.zoom_by(e.position.distance_to(other) / maxf(8.0, before.distance_to(other)), (e.position + other) / 2.0)
	place(field.position + (e.position - before) / 2.0)
	accept()


func _process(delta: float) -> void:
	place(field.position + _speed * delta)
	_speed *= maxf(0.0, 1.0 - FRICTION * delta)
	if _speed.length() < 20.0:
		halt()


# ── edges ───────────────────────────────────────────────────────────────────
## The sides where the board goes on.
func open_sides() -> Array:
	var low := _reach()
	var p := field.position
	var out: Array = []
	if p.x < -1.0:
		out.append(Vector2.LEFT)
	if low.x < 0.0 and p.x > low.x + 1.0:
		out.append(Vector2.RIGHT)
	if p.y < -1.0:
		out.append(Vector2.UP)
	if low.y < 0.0 and p.y > low.y + 1.0:
		out.append(Vector2.DOWN)
	return out


## A small arrow in the middle of every side where the board goes on.
func _draw_edges() -> void:
	for dir: Vector2 in open_sides():
		_arrow(size / 2.0 + dir * (size / 2.0 - Vector2(11, 11)), dir)


func _arrow(at: Vector2, dir: Vector2) -> void:
	var side := dir.orthogonal()
	edges.draw_circle(at, 10.0, Pal.INK)
	edges.draw_colored_polygon(PackedVector2Array([at + dir * 6.0, at - dir * 3.0 + side * 5.5, at - dir * 3.0 - side * 5.5]), Pal.PAPER_LIGHT)
