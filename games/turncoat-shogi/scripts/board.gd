extends Control
## The board: blue-grey flannel ruled with chalk, n by n squares filling the width less a slim
## edge. A tap picks the nearest square anywhere on the board; a drag from a square with a coat
## lifts it under the pointer. Drawing is in board_art.gd. Reads the host's state; changes nothing
## in the game. Squares are real buttons (cell.gd) for keyboard and screen readers.

const Words = preload("res://scripts/words.gd")
const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/board_art.gd")
const Cell = preload("res://scripts/cell.gd")

signal tapped(p: int)  # a tap, on the nearest square; a keyboard press on a square
signal dragged_from(p: int)  # a press on a coat moved far enough to be a drag
signal dropped(p: int)  # the drag was let go over this square
signal coat_to_pocket(v: int, from_global_pos: Vector2)  # a captured coat leaves for its pocket

const DRAG_PX := 12.0
const SLIDE_S := 0.16
const FLIP_S := 0.25
const FLY_S := 0.45
const POCKET_GAP := 0.7  # how far beyond the board a pocket lies, in squares

var host = null
var pal: Dictionary = {}
var n := 9
var edge := 6.0  # the slim edge round the flannel
var unit := 40.0  # side of one square
var origin := Vector2.ZERO  # top left of the square grid
var cells: Array = []

## Set while a move animates: the square whose coat is drawn by the animation instead, the
## move's own data and the progress of each stage (0..1).
var skip_sq := -1
var anim := {}
var fly := {}
var slide_t := 1.0
var flip_t := 1.0
var fly_t := 1.0
var dragging := false
var drag_v := 0
var drag_pos := Vector2.ZERO

var _tweens: Array = []
var _pressing := false
var _press := Vector2.ZERO
var _press_sq := -1


## Builds the squares for a board of `h.st["n"]` squares in the given look.
func setup(h, look: Dictionary) -> void:
	host = h
	pal = look
	n = int(host.st["n"])
	for c in cells:
		c.queue_free()
	cells.clear()
	mouse_filter = Control.MOUSE_FILTER_STOP
	for p in n * n:
		var c := Cell.new()
		c.point = p
		c.name = "Cell%d" % p
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.ring = pal["chalk"]
		c.pressed.connect(func() -> void: tapped.emit(p))
		add_child(c)
		cells.append(c)
	if not resized.is_connected(_place):
		resized.connect(_place)
	_place()
	refresh()


## Lays the squares out: the grid is centred and square inside the flannel.
func _place() -> void:
	if size.x <= 0.0 or size.y <= 0.0 or n <= 0:
		return
	edge = clampf(6.0 * size.x / 375.0, 4.0, 10.0)
	unit = (minf(size.x, size.y) - edge * 2.0) / n
	var span := unit * n
	origin = Vector2((size.x - span) / 2.0, (size.y - span) / 2.0).floor()
	for p in cells.size():
		var c: Button = cells[p]
		c.size = Vector2(unit, unit)
		c.position = rect_of(p).position
		c.reach = unit * 0.5
	queue_redraw()


## Whether the board is seen from side 1: then rows and columns are flipped.
func flipped() -> bool:
	return host != null and int(host.my_side()) == 1


## The square's column and row as drawn, from the viewer's left and top (0-based).
func disp(p: int) -> Vector2i:
	var col := p % n
	var row := p / n
	if flipped():
		col = n - 1 - col
		row = n - 1 - row
	return Vector2i(col, row)


func rect_of(p: int) -> Rect2:
	var d := disp(p)
	return Rect2(origin + Vector2(d) * unit, Vector2(unit, unit))


## Centre of a square.
func at(p: int) -> Vector2:
	return rect_of(p).get_center()


## The square nearest a local position; always a square on the board.
func nearest(pos: Vector2) -> int:
	var col := clampi(int(floor((pos.x - origin.x) / unit)), 0, n - 1)
	var row := clampi(int(floor((pos.y - origin.y) / unit)), 0, n - 1)
	if flipped():
		col = n - 1 - col
		row = n - 1 - row
	return row * n + col


## Reads the host and redraws, and gives each square its spoken name.
func refresh() -> void:
	if host == null:
		return
	for p in cells.size():
		cells[p].accessibility_name = spoken(p)
	queue_redraw()


## A square in words: where it is and what stands on it.
func spoken(p: int) -> String:
	var board: PackedInt32Array = host.st["board"]
	var d := disp(p)
	var where: String = tr("column %d, row %d") % [d.x + 1, d.y + 1]
	var v: int = board[p]
	if v == 0:
		return where + ", " + tr("Empty")
	return where + ", " + piece_name(v)


## "You: Silver", "Arlo: Rook, turned over": whose coat it is and what it can do now.
func piece_name(v: int) -> String:
	var raw := v & 15
	var who: String = host.side_name((v >> 4) & 1)
	if raw >= 9:
		return tr("%s: %s, turned over") % [who, Words.kind(raw - 8)]
	return tr("%s: %s") % [who, Words.kind(raw)]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pressing = true
			_press = e.position
			_press_sq = nearest(e.position)
		elif _pressing:
			_pressing = false
			if dragging:
				dragging = false
				skip_sq = -1
				# Let go outside the board: the coat goes back to its square.
				dropped.emit(nearest(e.position) if Rect2(Vector2.ZERO, size).has_point(e.position) else -1)
			elif e.position.distance_to(_press) <= DRAG_PX or nearest(e.position) == _press_sq:
				tapped.emit(_press_sq)  # a swipe over the board is not a tap
			queue_redraw()
			accept_event()
	elif e is InputEventMouseMotion and _pressing:
		if not dragging and e.position.distance_to(_press) > DRAG_PX:
			var v: int = host.st["board"][_press_sq]
			if host.can_lift(_press_sq):
				dragging = true
				drag_v = v
				skip_sq = _press_sq
				dragged_from.emit(_press_sq)
		if dragging:
			drag_pos = e.position
			queue_redraw()


func _draw() -> void:
	if unit <= 0.0 or host == null:
		return
	Art.paint(self)


## Animates a move: the coat slides 0.16 s, turns over in 0.25 s when the move turns it, and a
## captured coat leaves for the mover's pocket in 0.45 s. `before_v` is the moved piece's value
## before the move. The state is already final; nothing waits for the animation.
func play_move(m: int, captured_v: int, before_v: int, instant: bool) -> void:
	stop()
	var to := R.to_of(m)
	var from := R.from_of(m)
	var board: PackedInt32Array = host.st["board"]
	var mover := (int(board[to]) >> 4) & 1
	var pocket_y := size.y + unit * POCKET_GAP if mover == int(host.my_side()) else -unit * POCKET_GAP
	if captured_v != 0:
		var raw := captured_v & 15
		var base := raw - 8 if raw >= 9 else raw
		var start := at(to)
		coat_to_pocket.emit(captured_v, global_position + start)
		if not (instant or host.motion.reduced_motion):
			fly = {"v": base | (captured_v & 16), "start": start, "end": Vector2(start.x, pocket_y)}
			fly_t = 0.0
			var tf := create_tween()
			tf.tween_property(self, "fly_t", 1.0, FLY_S)
			tf.finished.connect(_fly_done)
			_tweens.append(tf)
	if instant or host.motion.reduced_motion:
		queue_redraw()
		return
	var from_pos := at(from) if from < n * n else Vector2(at(to).x, pocket_y)
	var turn := R.turns(m)
	anim = {"to": to, "start": from_pos, "before": before_v, "after": int(board[to]), "turn": turn}
	skip_sq = to
	slide_t = 0.0
	flip_t = 0.0 if turn else 1.0
	var tw := create_tween()
	tw.tween_property(self, "slide_t", 1.0, SLIDE_S)
	if turn:
		tw.tween_property(self, "flip_t", 1.0, FLIP_S)
	tw.finished.connect(_anim_done)
	_tweens.append(tw)
	queue_redraw()


func _anim_done() -> void:
	anim = {}
	skip_sq = -1
	slide_t = 1.0
	flip_t = 1.0
	queue_redraw()


func _fly_done() -> void:
	fly = {}
	fly_t = 1.0
	queue_redraw()


## Ends any animation at once: the board shows the final state.
func stop() -> void:
	for t in _tweens:
		if t is Tween and t.is_valid():
			t.kill()
	_tweens.clear()
	_anim_done()
	_fly_done()
