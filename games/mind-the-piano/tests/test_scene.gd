extends SceneTree
## The play screen in a real scene (scenes/main.tscn, scripts/main.gd, board.gd, piece.gd, place.gd):
## first launch shows room 0 with its hint arrow and opening sentence; taps on a piece move it, offer
## its places, refuse with a sentence, put it down again; a tap on free floor that the picked piece can
## cover moves it; undo and unlimited undo go back to the start exactly; undo after clearing brings the
## piano back; the hint says the distance first and the move second; following the hints clears rooms
## 0, 13, 27 and 45 in their least moves and the record is kept, a slower solve does not replace it;
## Next goes to the first room not cleared; a saved game resumes mid-room and in a cleared room; reduce
## motion ends at once. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Stave = preload("res://scripts/stave.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	I18n.apply("en")
	Save.write(_english())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var app = await _new_app()
	await test_first_launch(app)
	app.queue_free()
	await process_frame
	app = await _new_app()
	await test_tap_one_place(app)
	await test_tap_several_places(app)
	await test_tap_no_room(app)
	await test_tap_picked_again(app)
	await test_tap_covered_floor(app)
	await test_undo_random_moves(app)
	await test_undo_after_clear(app)
	await test_hint_steps(app)
	await test_slower_solve_keeps_best(app)
	await test_follow_hints(app)
	await test_next_button(app)
	await test_reduce_motion(app)
	app.queue_free()
	await process_frame
	await test_save_resume()
	Save.write(_english())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The saved defaults in English, so the sentences the tests read are the English ones.
func _english() -> Dictionary:
	var d := Save.defaults()
	d["lang"] = "en"
	return d


func _new_app() -> Node:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _i in 6:
		await process_frame
	app.instant = true
	return app


## The first piece in any room, from its start, that the test asks for: pred(room, pos, piece, reach).
## Returns [room index, piece index], or [] when no room has one.
func _find(pred: Callable) -> Array:
	for i in R.count():
		var r: Dictionary = R.room(i)
		var pos: PackedInt32Array = r["start"]
		for piece in pos.size():
			if pred.call(r, pos, piece, R.reach(r, pos, piece)):
				return [i, piece]
	return []


func _solve_by_hints(app) -> int:
	var steps := 0
	while not app.cleared() and steps < 200:
		var nx: Dictionary = Guide.next(app.room, app.pos)
		if nx.is_empty():
			break
		app.move(int(nx["piece"]), int(nx["to"]))
		steps += 1
	return steps


func test_first_launch(app) -> void:
	expect(app.room["i"] == 0, "first launch opens room 0")
	expect(app.board._hint_piece >= 0 and app.board._hint_way.size() >= 2, "room 0 shows its hint arrow on launch")
	expect(app.sentence.text == Words.opening(0), "the opening sentence is shown on launch: %s" % app.sentence.text)
	expect(app.undo_btn.disabled and app.moves.is_empty(), "nothing to undo on launch")


func test_tap_one_place(app) -> void:
	var found: Array = _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.size() == 1)
	expect(not found.is_empty(), "a room has a piece with exactly one place to go")
	if found.is_empty():
		return
	app.open_room(found[0], true)
	var piece: int = found[1]
	var to: int = R.reach(app.room, app.pos, piece)[0]
	app.board.pieces[piece].pressed.emit()
	expect(app.moves.size() == 1 and app.pos[piece] == to, "a tap on a piece with one place moves it there")
	expect(app.sel == -1 and app.board.places.is_empty(), "a single move leaves nothing picked")


func test_tap_several_places(app) -> void:
	var found: Array = _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.size() >= 2)
	expect(not found.is_empty(), "a room has a piece with several places to go")
	if found.is_empty():
		return
	app.open_room(found[0], true)
	var piece: int = found[1]
	var places: PackedInt32Array = R.reach(app.room, app.pos, piece)
	app.board.pieces[piece].pressed.emit()
	expect(app.sel == piece, "a tap on a piece with several places picks it up")
	expect(app.board.places.size() == places.size(), "every place is marked (%d of %d)" % [app.board.places.size(), places.size()])
	var last: int = places[places.size() - 1]
	app.board.places[app.board.places.size() - 1].pressed.emit()
	expect(app.moves.size() == 1 and app.pos[piece] == last, "tapping a marked place moves the piece there")


func test_tap_no_room(app) -> void:
	var found: Array = _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.is_empty())
	expect(not found.is_empty(), "a room has a piece with no room to move")
	if found.is_empty():
		return
	app.open_room(found[0], true)
	var before: PackedInt32Array = app.pos.duplicate()
	app.board.pieces[found[1]].pressed.emit()
	expect(app.sentence.text.contains("no room to move"), "a stuck piece is refused with a sentence: %s" % app.sentence.text)
	expect(app.pos == before and app.moves.is_empty() and app.sel == -1, "a refused tap changes nothing")


func test_tap_picked_again(app) -> void:
	var found: Array = _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.size() >= 2)
	if found.is_empty():
		expect(false, "a room has a piece with several places to go (picked again)")
		return
	app.open_room(found[0], true)
	app.board.pieces[found[1]].pressed.emit()
	expect(app.sel == found[1], "the piece is picked")
	app.board.pieces[found[1]].pressed.emit()
	expect(app.sel == -1 and app.board.places.is_empty(), "tapping the picked piece again puts it down")
	expect(app.moves.is_empty(), "putting a piece down is not a move")


## A press on free floor that the picked piece can cover sends it there, to the nearest such place.
func test_tap_covered_floor(app) -> void:
	var found: Array = _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.size() >= 2)
	if found.is_empty():
		expect(false, "a room has a piece that can move (covered floor)")
		return
	app.open_room(found[0], true)
	var room: Dictionary = app.room
	var piece: int = found[1]
	app.board.pieces[piece].pressed.emit()
	var reach: PackedInt32Array = R.reach(room, app.pos, piece)
	var target: int = reach[reach.size() - 1]
	var cell: int = R.cells_of(room, room["kinds"][piece], target)[0]
	var w: int = room["w"]
	var local: Vector2 = app.board.origin + Vector2(cell % w + 0.5, cell / w + 0.5) * app.board.unit
	var expected := -1
	var best := INF
	for a in reach:
		if R.cells_of(room, room["kinds"][piece], a).has(cell):
			var d: float = (app.board.spot(a) + app.board.pieces[piece].size / 2.0).distance_to(local)
			if d < best:
				best = d
				expected = a
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = local
	app.board._gui_input(ev)
	expect(expected >= 0 and app.pos[piece] == expected and app.moves.size() == 1, "a tap on floor the picked piece can cover moves it there")


func test_undo_random_moves(app) -> void:
	app.open_room(59, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	var snaps: Array = [app.pos.duplicate()]
	for _k in 200:
		var options: Array = []
		for p in app.pos.size():
			for t in R.reach(app.room, app.pos, p):
				options.append([p, t])
		if options.is_empty():
			break
		var pick: Array = options[rng.randi_range(0, options.size() - 1)]
		app.move(pick[0], pick[1])
		snaps.append(app.pos.duplicate())
		if app.cleared():
			break
	var made := snaps.size() - 1
	expect(made >= 50, "the random walk made %d moves" % made)
	var exact := true
	for k in made:
		app.on_undo()
		if app.pos != snaps[made - 1 - k]:
			exact = false
	expect(exact, "every undo gives back exactly the position before its move")
	expect(app.moves.is_empty() and app.pos == app.room["start"], "undo goes back to the start of the room")
	expect(app.undo_btn.disabled, "undo is off at the start")
	app.on_undo()
	expect(app.pos == app.room["start"], "undo at the start does nothing")


func test_undo_after_clear(app) -> void:
	app.open_room(0, true)
	var steps := _solve_by_hints(app)
	expect(app.cleared() and steps == int(app.room["min"]), "room 0 is cleared in its least moves (%d)" % steps)
	expect(not app.board.pieces[0].visible, "the piano has left the room")
	expect(app.data["best"].has("0"), "the cleared room keeps its record")
	var record: int = app.data["best"]["0"]
	app.on_undo()
	expect(app.board.pieces[0].visible and not app.cleared(), "undo after clearing brings the piano back")
	expect(app.data["best"]["0"] == record, "undo leaves the record as it was")


func test_hint_steps(app) -> void:
	var found := -1
	for i in range(1, R.count()):
		if int(R.room(i)["min"]) >= 2:
			found = i
			break
	app.open_room(found, true)
	app.on_hint()
	var left := Guide.left(app.room, app.pos)
	expect(app.hint_line == Words.distance(left), "the first hint gives only the distance (%s)" % app.hint_line)
	expect(app.board._hint_piece == -1, "the first hint marks no piece")
	expect(app.hint_why != "", "the hint keeps its explanation for Why?")
	app.on_hint()
	var nx: Dictionary = Guide.next(app.room, app.pos)
	expect(app.board._hint_piece == int(nx["piece"]) and app.board._hint_way.size() >= 2, "the second hint marks the piece and its way")
	app.move(int(nx["piece"]), int(nx["to"]))
	expect(app.board._hint_piece == -1 and app.hint_line == "", "a move clears the hint")


func test_slower_solve_keeps_best(app) -> void:
	app.data["best"] = {}
	app.open_room(0, true)
	var least := int(app.room["min"])
	_solve_by_hints(app)
	expect(app.data["best"]["0"] == least, "the least moves are the record")
	app.open_room(0, true)
	# A room where a first move leaves at least the least moves, so the solve through it is slower.
	var slow := -1
	var detour := -1
	for i in R.count():
		app.open_room(i, true)
		var r: Dictionary = app.room
		var start: PackedInt32Array = app.pos
		for t in R.reach(r, start, 0):
			if Guide.left(r, R.slide(r, start, 0, t)) >= int(r["min"]):
				slow = i
				detour = t
				break
		if slow >= 0:
			break
	expect(slow >= 0, "a room has a first move that leaves at least the least moves")
	if slow < 0:
		return
	app.data["best"] = {}
	app.open_room(slow, true)
	var best_least := int(app.room["min"])
	_solve_by_hints(app)
	expect(app.data["best"][str(slow)] == best_least, "room %d: the least moves are the record" % slow)
	app.open_room(slow, true)
	app.move(0, detour)
	var steps := 1 + _solve_by_hints(app)
	expect(app.cleared() and steps > best_least, "room %d: the slower solve takes %d moves against %d" % [slow, steps, best_least])
	expect(app.data["best"][str(slow)] == best_least, "room %d: a slower solve does not replace the record" % slow)


func test_follow_hints(app) -> void:
	for i in [0, 13, 27, 45]:
		app.data["best"].erase(str(i))
		app.open_room(i, true)
		var least := int(app.room["min"])
		var steps := 0
		while not app.cleared() and steps < 200:
			app.on_hint()
			app.on_hint()
			var nx: Dictionary = Guide.next(app.room, app.pos)
			if nx.is_empty():
				break
			app.move(int(nx["piece"]), int(nx["to"]))
			steps += 1
		expect(app.cleared() and steps == least, "following the hints clears room %d in %d moves (took %d)" % [i, least, steps])
		expect(app.data["best"].get(str(i)) == least, "room %d keeps its least moves as the record" % i)


func test_next_button(app) -> void:
	app.data["best"] = {"0": 3, "1": 3, "2": 3, "4": 5}
	app.open_room(3, true)
	app.next_btn.pressed.emit()
	expect(app.room["i"] == 5, "Next goes to the first room not cleared (%d)" % app.room["i"])
	var all := {}
	for i in R.count():
		all[str(i)] = int(R.room(i)["min"])
	all.erase("2")
	app.data["best"] = all
	app.open_room(59, true)
	app.next_btn.pressed.emit()
	expect(app.room["i"] == 2, "Next goes round to the first room not cleared (%d)" % app.room["i"])
	all["2"] = 3
	app.data["best"] = all
	app.open_room(17, true)
	app.next_btn.pressed.emit()
	expect(app.room["i"] == 18, "with all rooms cleared Next goes to the next one (%d)" % app.room["i"])
	app.data["best"] = {}


func test_reduce_motion(app) -> void:
	app.instant = false
	app.motion.reduced_motion = true
	app.open_room(13, true)
	var mover := -1
	for p in app.pos.size():
		if not R.reach(app.room, app.pos, p).is_empty():
			mover = p
			break
	expect(mover >= 0, "room 13 has a piece that can move for reduce motion")
	if mover >= 0:
		var reach: PackedInt32Array = R.reach(app.room, app.pos, mover)
		app.move(mover, reach[reach.size() - 1])
		expect(app.board.pieces[mover].position == app.board.spot(app.pos[mover]), "reduce motion puts the piece at its place at once")
		expect(not app.board._tweens.has(mover), "reduce motion starts no slide")
	app.open_room(0, true)
	_solve_by_hints(app)
	expect(app.cleared() and not app.board.leaving(), "reduce motion clears the room at once")
	expect(not app.board.pieces[0].visible, "reduce motion takes the piano out at once")
	expect(app.printed == Stave.ALL, "reduce motion prints the bar at once")
	app.instant = true
	app.motion.reduced_motion = false
	app.data["best"] = {}


## The state of a game in progress and of a cleared room comes back after a restart.
func test_save_resume() -> void:
	Save.write(_english())
	var first = await _new_app()
	first.open_room(13, true)
	var steps := 0
	while steps < 3:
		var nx: Dictionary = Guide.next(first.room, first.pos)
		if nx.is_empty():
			break
		first.move(int(nx["piece"]), int(nx["to"]))
		steps += 1
	var saved_pos: PackedInt32Array = first.pos.duplicate()
	first.queue_free()
	await process_frame
	var mid = await _new_app()
	expect(mid.room["i"] == 13 and mid.moves.size() == 3, "a saved game resumes in its room with its moves")
	expect(mid.pos == saved_pos and not mid.cleared(), "the resumed room is where it was left")
	mid.open_room(0, true)
	_solve_by_hints(mid)
	mid.queue_free()
	await process_frame
	var done = await _new_app()
	expect(done.room["i"] == 0 and done.cleared(), "a cleared room resumes cleared")
	expect(not done.board.pieces[0].visible, "a cleared room resumes with the piano out")
	expect(done.data["best"].has("0"), "the record of a cleared room is kept across a restart")
	done.queue_free()
	await process_frame
