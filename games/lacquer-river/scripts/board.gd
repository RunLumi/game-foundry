extends Control
## The board: a gold lacquer field of 9 by 10 points with a river through its middle. A tap picks
## the nearest point; a drag from one of the mover's pieces lifts it under the pointer. Drawing is
## in board_art.gd. Reads the host's state; changes nothing in the game. Points are real buttons
## (cell.gd) for keyboard and screen readers.

const Words = preload("res://scripts/words.gd")
const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/board_art.gd")
const Cell = preload("res://scripts/cell.gd")

signal tapped(p: int)  # a tap, on the nearest point; a keyboard press on a point
signal dragged_from(p: int)  # a press on a piece moved far enough to be a drag
signal dropped(p: int)  # the drag was let go over this point

const DRAG_PX := 12.0
const SLIDE_S := 0.16
const FALL_S := 0.5
const RIVER := 1.55  # the river band between rows 4 and 5, in units
const SPAN := Vector2(9.0, 9.0 + RIVER)  # the whole field in units
const EDGE := 5.0

var host = null
var pal: Dictionary = {}
var edge := EDGE
var unit := 40.0  # the distance between two files
var origin := Vector2.ZERO  # the point of file 0, row 0
var cells: Array = []

## Set while a move animates: the point whose piece is drawn by the animation instead.
var skip := -1
var anim := {}
var fall := {}
var slide_t := 1.0
var fall_t := 1.0
var dragging := false
var drag_v := 0
var drag_pos := Vector2.ZERO

var _tweens: Array = []
var _pressing := false
var _press := Vector2.ZERO
var _press_at := -1


## The board's height for a width, and the reverse.
static func height_for(width: float) -> float:
	return (width - EDGE * 2.0) / SPAN.x * SPAN.y + EDGE * 2.0


static func width_for(height: float) -> float:
	return (height - EDGE * 2.0) / SPAN.y * SPAN.x + EDGE * 2.0


func setup(h, look: Dictionary) -> void:
	host = h
	pal = look
	mouse_filter = Control.MOUSE_FILTER_STOP
	for p in R.POINTS:
		var c := Cell.new()
		c.point = p
		c.name = "Cell%d" % p
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.ring = pal["mark"]
		c.pressed.connect(func() -> void: tapped.emit(p))
		add_child(c)
		cells.append(c)
	resized.connect(_place)
	_place()
	refresh()


func _place() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	unit = minf((size.x - edge * 2.0) / SPAN.x, (size.y - edge * 2.0) / SPAN.y)
	origin = ((size - SPAN * unit) / 2.0 + Vector2(unit, unit) * 0.5).floor()
	for p in cells.size():
		var c: Button = cells[p]
		c.size = Vector2(unit, unit)
		c.position = at(p) - c.size / 2.0
		c.reach = unit * 0.47
	queue_redraw()


## The height of a row below row 0, in units: the lower bank lies beyond the river.
static func row_y(row: int) -> float:
	return float(row) if row <= 4 else float(row) - 1.0 + RIVER


@warning_ignore("integer_division")
func at(p: int) -> Vector2:
	return origin + Vector2(p % R.COLS, row_y(p / R.COLS)) * unit


## The water between the banks.
func river() -> Rect2:
	var top := origin.y + 4.0 * unit
	return Rect2(origin.x - unit * 0.5, top, unit * 9.0, unit * RIVER)


## The point nearest a local position; always a point on the board.
func nearest(pos: Vector2) -> int:
	var col := clampi(roundi((pos.x - origin.x) / unit), 0, R.COLS - 1)
	var y := (pos.y - origin.y) / unit
	var row := clampi(roundi(y), 0, 4)
	if y > 4.0 + RIVER / 2.0:
		row = clampi(roundi(y + 1.0 - RIVER), 5, R.ROWS - 1)
	return row * R.COLS + col


func refresh() -> void:
	if host == null:
		return
	for p in cells.size():
		cells[p].accessibility_name = spoken(p)
	queue_redraw()


## A point in words: where it is and what stands on it.
@warning_ignore("integer_division")
func spoken(p: int) -> String:
	var where: String = tr("column %d, row %d") % [p % R.COLS + 1, p / R.COLS + 1]
	var v: int = host.st["board"][p]
	where += _comma() + (tr("Empty") if v == 0 else tr("%s: %s") % [host.side_name(R.side_of(v)), Words.kind(R.type_of(v))])
	if p == host.sel:
		return tr("%s, selected") % where
	return tr("%s, can go here") % where if p in host.targets else where


static func _comma() -> String:
	var loc := TranslationServer.get_locale()
	return "، " if loc.begins_with("ar") else "，" if loc.begins_with("zh") else "、" if loc.begins_with("ja") else ", "


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pressing = true
			_press = e.position
			_press_at = nearest(e.position)
		elif _pressing:
			_pressing = false
			if dragging:
				dragging = false
				skip = -1
				# Let go outside the board: the piece goes back to its point.
				dropped.emit(nearest(e.position) if Rect2(Vector2.ZERO, size).has_point(e.position) else -1)
			elif e.position.distance_to(_press) <= DRAG_PX or nearest(e.position) == _press_at:
				tapped.emit(_press_at)  # a swipe over the board is not a tap
			queue_redraw()
			accept_event()
	elif e is InputEventMouseMotion and _pressing:
		if not dragging and e.position.distance_to(_press) > DRAG_PX and host.can_lift(_press_at):
			dragging = true
			drag_v = int(host.st["board"][_press_at])
			skip = _press_at
			dragged_from.emit(_press_at)
		if dragging:
			drag_pos = e.position
			queue_redraw()


func _draw() -> void:
	if unit > 0.0 and host != null:
		Art.paint(self)


## Animates a move that has already been made: the piece slides, a taken one falls into the river
## and drifts to its place there. Nothing waits for it.
func play_move(m: int, taken: int, instant: bool) -> void:
	stop()
	if instant or host.motion.reduced_motion:
		queue_redraw()
		return
	var to := R.to_of(m)
	if taken != 0:
		fall = {"v": taken, "start": at(to), "end": Art.berth(self, taken)}
		fall_t = 0.0
		var tf := create_tween()
		tf.tween_interval(SLIDE_S * 0.6)
		tf.tween_property(self, "fall_t", 1.0, FALL_S)
		tf.finished.connect(_fall_done)
		_tweens.append(tf)
	anim = {"to": to, "start": at(R.from_of(m)), "v": int(host.st["board"][to])}
	skip = to
	slide_t = 0.0
	var tw := create_tween()
	tw.tween_property(self, "slide_t", 1.0, SLIDE_S)
	tw.finished.connect(_slide_done)
	_tweens.append(tw)
	queue_redraw()


func _process(_delta: float) -> void:
	if not anim.is_empty() or not fall.is_empty():
		queue_redraw()


func _slide_done() -> void:
	anim = {}
	skip = -1
	slide_t = 1.0
	queue_redraw()


func _fall_done() -> void:
	fall = {}
	fall_t = 1.0
	queue_redraw()


## Ends any animation at once: the board shows the final state.
func stop() -> void:
	for t in _tweens:
		if t is Tween and t.is_valid():
			t.kill()
	_tweens.clear()
	dragging = false
	_slide_done()
	_fall_done()
