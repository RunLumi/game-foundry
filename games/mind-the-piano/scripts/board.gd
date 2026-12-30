extends Control
## The room on the screen: floor and walls (room_floor.gd), the pieces, and the dots that show where
## the picked piece can go. It only shows positions and reports taps and drags; main.gd plays them.

signal tapped(piece: int)
signal place_tapped(anchor: int)
signal dropped(piece: int, anchor: int)
signal floor_tapped

const R = preload("res://scripts/rules.gd")
const RoomFloor = preload("res://scripts/room_floor.gd")
const Piece = preload("res://scripts/piece.gd")
const Place = preload("res://scripts/place.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const MARGIN := 0.36  # the walls and a little air, in squares
const STEP_S := 0.09  # a slide's time for one square
const EXIT_S := 0.75

var pal: Dictionary = {}
var room: Dictionary = {}
var pos := PackedInt32Array()
var unit := 60.0
var origin := Vector2.ZERO
var ground: RoomFloor
var pieces: Array = []
var places: Array = []
var _tweens: Dictionary = {}
var _door: Tween = null
var _hint_way := PackedInt32Array()
var _hint_piece := -1
# A drag: the anchors free to the piece, the anchor it is nearest to, and where it started.
var _free := {}
var _near := -1
var _from := Vector2.ZERO


static func height_for(width: float, r: Dictionary) -> float:
	return width / (int(r["w"]) + 2.0 * MARGIN) * (int(r["h"]) + 2.0 * MARGIN)


static func width_of(u: float, r: Dictionary) -> float:
	return u * (int(r["w"]) + 2.0 * MARGIN)


func setup(p: Dictionary) -> void:
	pal = p
	layout_direction = Control.LAYOUT_DIRECTION_LTR  # a floor plan is never mirrored, in any language
	ground = RoomFloor.new()
	ground.pal = pal
	add_child(ground)
	resized.connect(_layout)


## Shows a room from nothing: all pieces new.
func open_room(r: Dictionary, at: PackedInt32Array) -> void:
	stop()
	clear_places()
	show_hint(-1, PackedInt32Array())
	for p in pieces:
		remove_child(p)
		p.queue_free()
	pieces = []
	room = r
	pos = at
	ground.room = r
	ground.open = 1.0 if R.solved(r, at) else 0.0
	var seen := {}
	for i in at.size():
		var p := Piece.new()
		p.index = i
		p.kind = r["kinds"][i]
		var family: int = mini(p.kind, 6)
		p.variant = int(seen.get(family, int(r["i"]) if family > 0 else 0))
		seen[family] = p.variant + 1
		p.mark = pal["mark"]
		p.halo = Color(pal["paper"], 0.92)
		p.name = "Piece%d" % i
		p.pressed.connect(func() -> void:
			if not p.was_dragged():
				tapped.emit(p.index))
		p.grabbed.connect(_grab)
		p.dragged.connect(_drag)
		p.released.connect(_release)
		add_child(p)
		pieces.append(p)
	_layout()
	_names()


func _layout() -> void:
	if room.is_empty():
		return
	unit = floorf(minf(size.x / (int(room["w"]) + 2.0 * MARGIN), size.y / (int(room["h"]) + 2.0 * MARGIN)))
	origin = ((size - Vector2(room["w"], room["h"]) * unit) / 2.0).floor()
	ground.origin = origin
	ground.unit = unit
	ground.size = size
	ground.queue_redraw()
	for t in _tweens.values():
		t.kill()
	_tweens = {}
	for i in pieces.size():
		pieces[i].fit(unit)
		pieces[i].position = spot(pos[i])
		pieces[i].modulate.a = 1.0
	pieces[0].visible = not R.solved(room, pos)
	for p in places:
		p.place(unit, spot(p.anchor), pieces[p.piece].size)
	_arrow().queue_redraw()


func spot(anchor: int) -> Vector2:
	return origin + Vector2(anchor % int(room["w"]), anchor / int(room["w"])) * unit


func _names() -> void:
	for i in pieces.size():
		var a := pos[i]
		pieces[i].accessibility_name = I18n.t("%s, row %d, column %d") % [Words.piece_name(pieces[i].kind, pieces[i].variant), a / int(room["w"]) + 1, a % int(room["w"]) + 1]


## Shows a move. The position is final at once; the piece slides after it, square by square along
## `way`, or straight to its place when `way` is only that place (the end of a drag).
func play(piece: int, way: PackedInt32Array, next: PackedInt32Array, instant: bool) -> void:
	pos = next
	_names()
	var p: Piece = pieces[piece]
	if _tweens.has(piece):
		_tweens[piece].kill()
	p.lift = 0.0
	p.z_index = 0
	if way.size() > 1:
		p.position = spot(way[0])  # it may still be on its way from the move before
	if instant or way.is_empty():
		p.position = spot(next[piece])
		return
	var tw := create_tween()
	_tweens[piece] = tw
	for k in range(mini(1, way.size() - 1), way.size()):
		tw.tween_property(p, "position", spot(way[k]), STEP_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if k == way.size() - 1 else Tween.EASE_IN_OUT)


## The piano leaves: the door swings, the piano rolls out, and `then` is called.
func leave(instant: bool, then: Callable) -> void:
	stop_door()
	var p: Piece = pieces[0]
	if instant:
		ground.open = 1.0
		ground.queue_redraw()
		p.visible = false
		then.call()
		return
	var out := RoomFloor.outward(room["side"])
	p.z_index = 3
	_door = create_tween()
	_door.tween_interval(STEP_S * 2.0)
	_door.tween_method(_swing, 0.0, 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_door.tween_callback(then)
	_door.tween_property(p, "position", spot(room["goal"]) + out * unit * 2.3, EXIT_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_door.parallel().tween_property(p, "modulate:a", 0.0, EXIT_S * 0.45).set_delay(EXIT_S * 0.55)
	_door.tween_callback(func() -> void:
		p.visible = false
		p.z_index = 0)


func _swing(t: float) -> void:
	ground.open = clampf(t, 0.0, 1.0)
	ground.queue_redraw()


func leaving() -> bool:
	return _door != null and _door.is_valid() and _door.is_running()


func stop_door() -> void:
	if _door != null:
		_door.kill()
	_door = null


## Every animation ends now, at its last picture.
func stop() -> void:
	_near = -1  # a finger that still holds a piece holds nothing any more
	stop_door()
	if not room.is_empty():
		ground.open = 1.0 if R.solved(room, pos) else 0.0
		_layout()


# ── marks ───────────────────────────────────────────────────────────────────
func pick(piece: int, anchors: PackedInt32Array) -> void:
	clear_places()
	if piece < 0:
		return
	pieces[piece].picked = true
	pieces[piece].lift = 1.0
	pieces[piece].z_index = 1
	for a in anchors:
		var b := Place.new()
		b.setup(pal, piece, a)
		b.accessibility_name = I18n.t("Move here: row %d, column %d") % [a / int(room["w"]) + 1, a % int(room["w"]) + 1]
		b.pressed.connect(func() -> void: place_tapped.emit(a))
		add_child(b)
		b.place(unit, spot(a), pieces[piece].size)
		places.append(b)


func clear_places() -> void:
	for b in places:
		remove_child(b)
		b.queue_free()
	places = []
	for p in pieces:
		p.picked = false
		p.lift = 0.0
		p.z_index = 0


## Marks the hint's piece, and draws its way. -1 clears it.
func show_hint(piece: int, way: PackedInt32Array) -> void:
	for p in pieces:
		p.hinted = p.index == piece
	_hint_piece = piece
	_hint_way = way
	_arrow().queue_redraw()


## The piece the arrow marks, or -1, and the place it points to.
func hint_piece() -> int:
	return _hint_piece


func hint_target() -> int:
	return _hint_way[-1] if not _hint_way.is_empty() else -1


## Where the arrow leads, for a screen reader.
func hint_place() -> String:
	var a := hint_target()
	return I18n.t("Move here: row %d, column %d") % [a / int(room["w"]) + 1, a % int(room["w"]) + 1]


func _arrow() -> Control:
	var a := get_node_or_null("Arrow") as Control
	if a == null:
		a = Control.new()
		a.name = "Arrow"
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		a.z_index = 4
		a.draw.connect(_draw_arrow.bind(a))
		add_child(a)
	return a


func _draw_arrow(a: Control) -> void:
	if _hint_piece < 0 or _hint_way.size() < 2 or _hint_piece >= pieces.size():
		return
	var half: Vector2 = pieces[_hint_piece].size / 2.0
	var pts := PackedVector2Array()
	for s in _hint_way:
		pts.append(spot(s) + half)
	var end := pts[-1]
	var d := (end - pts[-2]).normalized()
	for pass_ in 2:
		var c: Color = Color(pal["paper"], 0.95) if pass_ == 0 else pal["mark"]
		var w := maxf(4.0, unit * 0.08) * (2.0 if pass_ == 0 else 1.0)
		a.draw_polyline(pts, c, w, true)
		var g := unit * (0.30 if pass_ == 0 else 0.22)
		a.draw_colored_polygon(PackedVector2Array([end + d * g, end - d * g * 0.5 + d.orthogonal() * g * 0.9, end - d * g * 0.5 - d.orthogonal() * g * 0.9]), c)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var c: Vector2 = ((e.position - origin) / unit).floor()
		if c.x < 0 or c.y < 0 or c.x >= room["w"] or c.y >= room["h"]:
			floor_tapped.emit()
			return
		# A tap on free floor that a picked piece can cover sends it there, to the nearest such place.
		var best := -1
		var off := INF
		for b in places:
			if R.cells_of(room, room["kinds"][b.piece], b.anchor).has(int(c.y) * int(room["w"]) + int(c.x)):
				var d: float = (spot(b.anchor) + pieces[b.piece].size / 2.0).distance_to(e.position)
				if d < off:
					off = d
					best = b.anchor
		if best >= 0:
			place_tapped.emit(best)
		else:
			floor_tapped.emit()


# ── dragging ────────────────────────────────────────────────────────────────
func _grab(p: Piece) -> void:
	clear_places()
	show_hint(-1, PackedInt32Array())
	_free = {}
	_near = -1
	if R.solved(room, pos):
		return
	if _tweens.has(p.index):
		_tweens[p.index].kill()
	_near = pos[p.index]
	_from = spot(_near)
	_free[_near] = true
	for a in R.reach(room, pos, p.index):
		_free[a] = true
	p.position = _from
	p.lift = 1.0
	p.z_index = 1


## The piece keeps to the free ways: it moves along the edges between neighbouring free places,
## always from where it is, so it can never jump over another piece.
func _drag(p: Piece, by: Vector2) -> void:
	if _near < 0:
		return
	var want := _from + by
	var w: int = room["w"]
	for _i in 8:
		var here := spot(_near)
		var best := here
		var to := _near
		for d in [-1, 1, -w, w]:
			var a: int = _near + d
			if not _free.has(a) or (absi(d) == 1 and a / w != _near / w):
				continue
			var q := Geometry2D.get_closest_point_to_segment(want, here, spot(a))
			if q.distance_squared_to(want) < best.distance_squared_to(want) - 0.01:
				best = q
				to = a
		p.position = best
		if to == _near or best.distance_to(spot(to)) > unit * 0.5:
			break
		_near = to


func _release(p: Piece, kept: bool) -> void:
	if _near < 0:
		return
	if not kept:
		_near = pos[p.index]
	var a := _near
	_near = -1
	p.lift = 0.0
	p.z_index = 0
	if a == pos[p.index]:
		p.position = spot(a)
	dropped.emit(p.index, a)
