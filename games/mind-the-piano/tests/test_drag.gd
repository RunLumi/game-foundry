extends SceneTree
## Dragging with real mouse events through the viewport (root.push_input), with Larger text off, at
## 390x844 and with animation on: a drag along free floor commits one move to the nearest place, a drag
## round a corner works, a drag towards an occupied square leaves the piece where it was, during a drag
## the piece never overlaps another piece (checked after every motion step), a wobble under 9 px is a
## tap, no extra tap follows a drag, a drag on a cleared room does nothing, and a press on a corner
## sofa's empty square goes to whatever lies there. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

var checks := 0
var failures := 0
var app = null
var overlap_steps := 0  # motion steps at which the dragged piece overlapped another
var dragged := -1  # the piece the test is dragging


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("drag test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(6)
	app.instant = false
	await test_drag_along_floor()
	await test_drag_round_a_corner()
	await test_drag_into_occupied_square()
	await test_wobble_is_a_tap()
	await test_drag_on_cleared_room()
	await test_press_on_corner_sofa_gap()
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


## Waits until the slide that a drop starts has ended (a drop animates the last step, as a move does).
func _settle(piece: int) -> void:
	var n := 0
	while app.board._tweens.has(piece) and app.board._tweens[piece].is_running() and n < 300:
		await process_frame
		n += 1
	await _frames(2)


func _open(i: int) -> void:
	app.open_room(i, true)
	await _frames(4)


# ── events ──────────────────────────────────────────────────────────────────
func _button(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(ev)


func _motion(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev)


## Presses at `route[0]`, moves through the rest in small steps, and releases at the last point.
## After every motion step the dragged piece is checked against the others.
func _drag(route: Array) -> void:
	_button(route[0], true)
	for k in range(1, route.size()):
		var a: Vector2 = route[k - 1]
		var b: Vector2 = route[k]
		var steps := maxi(1, ceili(a.distance_to(b) / 4.0))
		for s in range(1, steps + 1):
			_motion(a.lerp(b, float(s) / steps))
			if dragged >= 0 and _overlaps(dragged):
				overlap_steps += 1
	_button(route[route.size() - 1], false)


## Global point at the middle of the first square a piece covers, where a finger can grip it.
func _grip(piece: int) -> Vector2:
	var b = app.board
	var r: Dictionary = app.room
	var cell: int = R.cells_of(r, r["kinds"][piece], app.pos[piece])[0]
	var local: Vector2 = b.origin + Vector2(cell % int(r["w"]) + 0.5, cell / int(r["w"]) + 0.5) * b.unit
	return b.get_global_transform() * local


## A route for piece `piece` that follows the given anchors: the finger moves as far as the anchors do.
func _route(piece: int, anchors: PackedInt32Array) -> Array:
	var b = app.board
	var out: Array = []
	var start: Vector2 = _grip(piece)
	var origin_local: Vector2 = b.spot(anchors[0])
	for a in anchors:
		out.append(start + (b.spot(a) - origin_local))
	return out


## Does the piece's (shrunk by 2 px) footprint touch another piece's?
func _overlaps(piece: int) -> bool:
	var b = app.board
	var u: float = b.unit
	var mine: Array = []
	for c in R.CELLS[app.room["kinds"][piece]]:
		mine.append(Rect2(b.pieces[piece].position + Vector2(c) * u, Vector2.ONE * u).grow(-2.0))
	for q in b.pieces.size():
		if q == piece or not b.pieces[q].visible:
			continue
		for c in R.CELLS[app.room["kinds"][q]]:
			var r := Rect2(b.pieces[q].position + Vector2(c) * u, Vector2.ONE * u).grow(-2.0)
			for m in mine:
				if m.intersects(r):
					return true
	return false


## A room and piece whose route through `want` is straight or has a corner; `path` is the way.
func _find_route(want: String) -> Array:
	for i in R.count():
		var r: Dictionary = R.room(i)
		var pos: PackedInt32Array = r["start"]
		var w: int = r["w"]
		for piece in pos.size():
			for t in R.reach(r, pos, piece):
				var path := R.path(r, pos, piece, t)
				if path.size() < 3:
					continue
				var same_row := true
				var same_col := true
				for a in path:
					same_row = same_row and a / w == path[0] / w
					same_col = same_col and a % w == path[0] % w
				var straight := same_row or same_col
				if (want == "straight" and straight) or (want == "corner" and not straight):
					return [i, piece, path]
	return []


func test_drag_along_floor() -> void:
	var found := _find_route("straight")
	expect(not found.is_empty(), "a room has a piece that can slide two squares in a line")
	if found.is_empty():
		return
	await _open(found[0])
	var piece: int = found[1]
	var path: PackedInt32Array = found[2]
	var to: int = path[path.size() - 1]
	dragged = piece
	_drag(_route(piece, path))
	await _settle(piece)
	dragged = -1
	expect(app.moves.size() == 1 and app.pos[piece] == to, "a drag along free floor is one move to the nearest place (moves %d)" % app.moves.size())
	expect(overlap_steps == 0, "during a straight drag the piece never overlaps another (%d)" % overlap_steps)
	expect(app.board.pieces[piece].position == app.board.spot(to), "the piece settles on its square")


func test_drag_round_a_corner() -> void:
	var found := _find_route("corner")
	expect(not found.is_empty(), "a room has a piece that must turn a corner to reach a square")
	if found.is_empty():
		return
	await _open(found[0])
	var piece: int = found[1]
	var path: PackedInt32Array = found[2]
	var to: int = path[path.size() - 1]
	var before := overlap_steps
	dragged = piece
	_drag(_route(piece, path))
	await _settle(piece)
	dragged = -1
	expect(app.moves.size() == 1 and app.pos[piece] == to, "a drag round a corner is one move to the square it ends on (moves %d)" % app.moves.size())
	expect(overlap_steps == before, "during a corner drag the piece never overlaps another")


func test_drag_into_occupied_square() -> void:
	await _open(0)
	var room: Dictionary = app.room
	var w: int = room["w"]
	var pos: PackedInt32Array = app.pos
	var chosen := -1
	for p in pos.size():
		var a: int = pos[p]
		if a % w >= w - 1:
			continue
		var cells := R.cells_of(room, room["kinds"][p], a + 1)
		if cells.is_empty() or R.reach(room, pos, p).has(a + 1):
			continue
		var occupied := false
		for c in cells:
			if R.piece_at(room, pos, c) != R.FLOOR:
				occupied = true
		if occupied:
			chosen = p
			break
	expect(chosen >= 0, "room 0 has a piece with an occupied square to its right")
	if chosen < 0:
		return
	var before: PackedInt32Array = app.pos.duplicate()
	var grip := _grip(chosen)
	var unit: float = app.board.unit
	dragged = chosen
	_drag([grip, grip + Vector2(unit * 0.5, 0), grip + Vector2(unit * 1.5, 0)])
	await _frames(2)
	dragged = -1
	expect(app.pos == before and app.moves.is_empty(), "a drag into an occupied square leaves the piece where it was and records no move")
	expect(app.board.pieces[chosen].position == app.board.spot(before[chosen]), "the piece is back on its square")


func test_wobble_is_a_tap() -> void:
	await _open(0)
	var found_piece := -1
	for p in app.pos.size():
		if R.reach(app.room, app.pos, p).size() >= 2:
			found_piece = p
			break
	expect(found_piece >= 0, "room 0 has a piece with several places to go")
	if found_piece < 0:
		return
	var grip := _grip(found_piece)
	dragged = found_piece
	_drag([grip, grip + Vector2(5, 0)])
	await _frames(2)
	dragged = -1
	expect(app.sel == found_piece, "a wobble under 9 px picks the piece up as a tap")
	expect(app.moves.is_empty(), "a wobble is not a move")
	await _frames(1)
	expect(app.moves.is_empty() and app.sel == found_piece, "no extra tap follows a drag")


func test_drag_on_cleared_room() -> void:
	await _open(0)
	app.instant = true
	var steps := 0
	while not app.cleared() and steps < 200:
		var nx: Dictionary = Guide.next(app.room, app.pos)
		if nx.is_empty():
			break
		app.move(int(nx["piece"]), int(nx["to"]))
		steps += 1
	app.instant = false
	expect(app.cleared(), "room 0 is cleared for the drag test")
	var before: PackedInt32Array = app.pos.duplicate()
	var moves_before: int = app.moves.size()
	var piece := 1
	var grip := _grip(piece)
	var unit: float = app.board.unit
	dragged = piece
	_drag([grip, grip + Vector2(unit * 1.0, 0), grip + Vector2(unit * 2.0, 0)])
	await _frames(2)
	dragged = -1
	expect(app.pos == before and app.moves.size() == moves_before, "a drag on a cleared room does nothing")


## The corner sofa's empty square: whatever lies there takes the press (a piece, or the floor).
func test_press_on_corner_sofa_gap() -> void:
	var found: Array = []
	for i in R.count():
		var r: Dictionary = R.room(i)
		var pos: PackedInt32Array = r["start"]
		for p in pos.size():
			if int(r["kinds"][p]) >= 6:
				found = [i, p]
				break
		if not found.is_empty():
			break
	expect(not found.is_empty(), "a room has a corner sofa")
	if found.is_empty():
		return
	await _open(found[0])
	var room: Dictionary = app.room
	var w: int = room["w"]
	var piece: int = found[1]
	var anchor: int = app.pos[piece]
	var cells: Array = R.CELLS[room["kinds"][piece]]
	var gap := Vector2i(-1, -1)
	for x in 2:
		for y in 2:
			if not cells.has(Vector2i(x, y)):
				gap = Vector2i(x, y)
	expect(gap.x >= 0, "a corner sofa has an empty square in its box")
	if gap.x < 0:
		return
	var cell := (anchor % w + gap.x) + (anchor / w + gap.y) * w
	var occupant: int = R.piece_at(room, app.pos, cell)
	var tapped: Array = []
	var floors: Array = []
	app.board.tapped.connect(func(p: int) -> void: tapped.append(p))
	app.board.floor_tapped.connect(func() -> void: floors.append(1))
	var local: Vector2 = app.board.origin + Vector2(cell % w + 0.5, cell / w + 0.5) * app.board.unit
	var at: Vector2 = app.board.get_global_transform() * local
	var before: PackedInt32Array = app.pos.duplicate()
	_button(at, true)
	_button(at, false)
	await _frames(2)
	if occupant >= 0:
		expect(tapped == [occupant] and floors.is_empty(), "the empty square of a corner sofa lying on piece %d goes to that piece" % occupant)
	else:
		expect(tapped.is_empty() and floors.size() == 1, "the empty square of a corner sofa on the floor goes to the floor")
