extends Control
## The open drawer: its loose pieces side by side, at the size they have on the board when there is room.
## A tap chooses a piece, a sideways stroke pushes the drawer along, and an upward stroke (or holding
## still) takes the piece out. Nothing ever lies on top of anything else.

const Display = preload("res://scripts/kit/display.gd")
const PieceArt = preload("res://scripts/piece_art.gd")
const Look = preload("res://scripts/kit/skin.gd")

signal picked(id: int)
signal lifted(id: int, at: Vector2)  ## all positions are global
signal carried(at: Vector2)
signal dropped(at: Vector2)
signal put_back(id: int)  ## lifted by holding still and let go in the same spot: a slow tap

const SLOT_MIN := 50.0
const GAP := 12.0
const PAD := 10.0
const HOLD := 0.35
const STILL := 10.0  # a finger that moved less has not moved

var pal: Dictionary = {}
var tex: Texture2D
var pieces: Array = []
var ids: Array = []
var chosen := -1
var gone := -1  # in the player's hand
var unit := 1.0
var offset := 0.0
var _slots: Array[Rect2] = []
var _long := 0.0
var _down := false
var _from := Vector2.ZERO
var _from_offset := 0.0
var _mode := ""  # "", "slide" or "carry"
var _held := 0.0
var _speed := 0.0


func _ready() -> void:
	clip_contents = true
	resized.connect(_resized)


func _resized() -> void:
	relay()
	if offset > 0.0 and chosen >= 0 and not _down:
		show_piece(chosen)


func fill(new_ids: Array, keep: bool = false) -> void:
	ids = new_ids
	if not keep:
		offset = 0.0
		_speed = 0.0
	relay()


func scale_of(id: int) -> float:
	var box: Rect2 = pieces[id]["box"]
	return minf(unit, (size.y - 20.0) / box.size.y)


func relay() -> void:
	_slots.clear()
	var x := PAD
	for id in ids:
		var w := maxf(SLOT_MIN, pieces[id]["box"].size.x * scale_of(id) + GAP)
		_slots.append(Rect2(x, 0, w, size.y))
		x += w
	_long = x + PAD
	if _long < size.x:  # few pieces lie in the middle
		for i in _slots.size():
			_slots[i].position.x += (size.x - _long) / 2.0
	_clamp()
	queue_redraw()


func _clamp() -> void:
	offset = clampf(offset, 0.0, maxf(0.0, _long - size.x))


func at(p: Vector2) -> int:
	for i in _slots.size():
		if _slots[i].has_point(p + Vector2(offset, 0)):
			return ids[i]
	return -1


## Where a piece lies on the screen, for the hand that brings it back.
func spot(id: int) -> Vector2:
	var i := ids.find(id)
	return get_global_rect().get_center() if i < 0 else global_position + _slots[i].get_center() - Vector2(offset, 0)


## Pushes the drawer along until a piece is in view.
func show_piece(id: int) -> void:
	var i := ids.find(id)
	if i >= 0:
		offset = _slots[i].get_center().x - size.x / 2.0
		_clamp()
		queue_redraw()


func _process(delta: float) -> void:
	if _down and _mode == "":
		_held += delta
		if _held > HOLD:
			_lift(_from)
	elif not _down and absf(_speed) > 8.0:
		offset += _speed * delta
		_speed *= pow(0.02, delta)
		_clamp()
		queue_redraw()


func _lift(p: Vector2) -> void:
	var id := at(_from)
	if id < 0:
		return
	_mode = "carry"
	lifted.emit(id, global_position + p)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
		offset += 60.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0
		_clamp()
		queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_mode = ""
			_held = 0.0
			_speed = 0.0
			_from = e.position
			_from_offset = offset
		elif _down:
			_down = false
			if _mode == "carry" and e.position.distance_to(_from) < STILL:
				put_back.emit(at(_from))
			elif _mode == "carry":
				dropped.emit(global_position + e.position)
			elif _mode == "" and at(e.position) >= 0:
				picked.emit(at(e.position))
			_mode = ""
	elif e is InputEventMouseMotion and _down:
		var way: Vector2 = e.position - _from
		if _mode == "" and way.length() > STILL:
			if way.y < 0.0 and absf(way.y) > absf(way.x) * 0.8 and at(_from) >= 0:
				_lift(e.position)
			else:
				_mode = "slide"
		if _mode == "slide":
			offset = _from_offset - way.x
			_speed = -e.velocity.x
			_clamp()
			queue_redraw()
		elif _mode == "carry":
			carried.emit(global_position + e.position)


## The finger is gone without being lifted: a call came in, or a sheet opened.
func let_go() -> void:
	if _down and _mode == "carry":
		dropped.emit(Vector2(-9999, -9999))
	_down = false
	_mode = ""


func _draw() -> void:
	if pal.is_empty() or tex == null:
		return
	draw_style_box(Look.box(pal["tray"], 10, pal["tray_edge"], 2), Rect2(Vector2.ZERO, size))
	draw_style_box(Look.box(Color.WHITE if Display.high_contrast else pal["bed"], 6), Rect2(Vector2(5, 5), size - Vector2(10, 10)))
	for i in ids.size():
		var id: int = ids[i]
		var r := _slots[i]
		r.position.x -= offset
		if id == gone or r.end.x < -4.0 or r.position.x > size.x + 4.0:
			continue
		var k := scale_of(id)
		var mid := r.get_center() - Vector2(0, 5.0 if id == chosen else 0.0)
		var o: Vector2 = mid - pieces[id]["box"].get_center() * k
		PieceArt.draw(self, pieces[id], o, k, tex, pal, 6.0 if id == chosen else 2.0)
		if id == chosen:
			PieceArt.ring(self, pieces[id]["poly"], o, k, pal, 2.5)
	# A dark lip where the drawer goes on.
	if offset > 1.0:
		draw_rect(Rect2(2, 6, 5, size.y - 12), Color(pal["tray_edge"], 0.75))
	if offset < _long - size.x - 1.0:
		draw_rect(Rect2(size.x - 7, 6, 5, size.y - 12), Color(pal["tray_edge"], 0.75))
