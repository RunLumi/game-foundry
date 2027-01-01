extends SceneTree
## The game played through its real scene (scenes/main.tscn): the first lesson goes on by what is laid; roads
## are laid by simulated drags, by taps (a square, then the one beside it) and by the squares' own buttons, and
## each is finished when rules.gd says so; a tap on a stretch and a drag back along it lift it; a fast drag
## lays the stretches it skipped, and a finger trembling on a border lays nothing twice; undo (300 steps),
## start again (undone by undo); the hint first shows a stretch with its reason and, asked again, lays it and
## marks the road as helped; a wrong stretch is shown first and lifted; a fork, a ring closed too early, a
## number passed and a field called at twice are shown and said; a road is kept when the map is left and when
## the game is started again; the cart drives only when motion is allowed; 3,000 random moves keep every
## invariant; every square of every map has a spoken name; no two fields with a hedge between them share a
## crop. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Parish = preload("res://scripts/parish.gd")
const Palette = preload("res://scripts/palette.gd")
const Clerk = preload("res://scripts/clerk.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(400.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	run.call_deferred()


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _fresh() -> void:
	if app != null:
		app.queue_free()
		await _frames(2)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)


func _button(pos: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = pos
	return e


func _move(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	return e


## A finger goes down on the first point, moves through the others and is lifted.
func _drag_points(points: Array) -> void:
	var m = app.field_map
	m._gui_input(_button(points[0], true))
	for k in range(1, points.size()):
		# on the way, a point a third and two thirds along, as a real finger reports
		for t in [0.33, 0.66, 1.0]:
			m._gui_input(_move((points[k - 1] as Vector2).lerp(points[k], t)))
	m._gui_input(_button(points[-1], false))


func _drag(squares: Array) -> void:
	_drag_points(squares.map(func(c: int) -> Vector2: return app.field_map.middle(c)))


func _tap(pos: Vector2) -> void:
	app.field_map._gui_input(_button(pos, true))
	app.field_map._gui_input(_button(pos, false))


func _answer() -> Array:
	var out: Array = []
	for e in app.board.ne:
		out.append(app.board.answer[e] == Rules.ON)
	return out


func _kinds() -> Array:
	return app.trouble.map(func(t: Dictionary) -> String: return t["kind"])


func _invariants(label: String) -> void:
	var b = app.board
	expect(app.road.size() == b.ne, "%s: the road has a place for every stretch" % label)
	expect(app.done == b.is_done(app.road), "%s: finished is what rules.gd says" % label)
	expect(app.past.size() <= app.PAST, "%s: no more than 300 steps are kept" % label)
	expect(not app.done or app.trouble.is_empty(), "%s: a finished road shows no problem" % label)
	expect(app.field_map.road == app.road and app.field_map.board == b, "%s: the map draws this road" % label)
	expect(app.pointing < b.ne and app.selected < b.w * b.h, "%s: the hint and the chosen square are on the map" % label)
	expect(app.status.text != "" and not app.status.text.contains("%"), "%s: the status line says something: %s" % [label, app.status.text])
	var kept: Array = Save.road(app.data["roads"].get(str(app.index)), app.index)
	expect((kept.is_empty() and app.laid() == 0) or kept == app.road, "%s: the road is saved as it stands" % label)
	expect(app.next_btn.visible == app.done and app.undo_btn.visible != app.done and app.hint_btn.visible != app.done, "%s: the buttons fit the state" % label)
	expect(app.field_map.locked == app.done, "%s: a finished map is closed to the finger" % label)
	if app.done:
		expect(app.data["done"].has(str(app.index)), "%s: a finished road is written down" % label)


func _names(label: String) -> void:
	expect(app.field_map.buttons.size() == app.board.w * app.board.h, "%s: every square is a button" % label)
	for c in app.field_map.buttons.size():
		var name: String = app.field_map.buttons[c].accessibility_name
		expect(name != "" and not name.contains("%") and name.contains(str(c / app.board.w + 1)), "%s: square %d has a spoken name: %s" % [label, c, name])
		expect(app.field_map.buttons[c].focus_mode == Control.FOCUS_ALL, "%s: square %d can be reached by keys" % [label, c])


func run() -> void:
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	await _fresh()
	test_data()
	await test_first_lesson_and_drag()
	await test_taps()
	test_keys()
	test_lifting()
	test_undo_and_again()
	test_hint()
	test_wrong()
	test_problems()
	await test_kept()
	await test_real_input()
	test_page_close_is_quiet()
	test_cart()
	test_random()
	test_every_map()
	await test_last_map()
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_data() -> void:
	expect(Parish.count() == 180 and Parish.PARISHES.size() == 6, "180 maps in six parishes")
	expect(Parish.names_in_file() == Parish.PARISHES, "the parishes are named as in data/fields.json")
	var used := {}
	for i in Parish.count():
		var b = Parish.board(i)
		var crops: PackedInt32Array = Parish.crops(i)
		expect(crops.size() == b.number.size(), "map %d: every field has a crop" % i)
		for f in crops.size():
			expect(crops[f] >= 0 and crops[f] < Palette.CROPS, "map %d field %d: a crop there is" % [i, f])
			used[crops[f]] = true
		for pair in b.hedges:
			expect(crops[b.field[pair.x]] != crops[b.field[pair.y]], "map %d: the fields on both sides of a hedge differ (%d, %d)" % [i, pair.x, pair.y])
		for f in b.number.size():
			var s: int = Parish.stone_square(b, f)
			expect(b.field[s] == f and (s < b.w or b.field[s - b.w] != f) and (s % b.w == 0 or b.field[s - 1] != f), "map %d field %d: the milestone stands where two hedges meet" % [i, f])
	expect(used.size() >= 4, "at least four crops, each with its own pattern (%d)" % used.size())
	for why in range(1, 16):
		expect(Clerk.REASONS.has(why) and String(Clerk.REASONS[why]).ends_with("."), "reason %d has its sentence" % why)
	expect(Clerk.reason({"edge": 0, "why": 0, "subject": 0, "wrong": false}) == Clerk.RUNS, "no reason is claimed where rules.gd gave none")
	expect(Clerk.reason({"edge": 0, "why": 0, "subject": 0, "wrong": true}) == Clerk.WRONG, "a wrong stretch is called that")
	expect(Clerk.reason({"edge": 0, "why": Rules.R_TRY_ON, "subject": 0, "wrong": false}) == "Without this stretch the road cannot be finished.", "a supposition is said to be one")


func test_first_lesson_and_drag() -> void:
	expect(app.index == 0 and app.laid() == 0 and not app.done, "a new player opens straight on the first map, with no road")
	expect(not app.pages.is_open(), "no page covers the first map")
	expect(app.coach_step() == 1 and app.status.text == Clerk.COACH_DRAG, "the first lesson says to drag")
	expect(app.field_map.coach >= 0 and app.board.answer[app.field_map.coach] == Rules.ON, "and shows a stretch of the road to lay")
	expect(app.place_btn.text == "Low Meadow · 1", "the map is named (%s)" % app.place_btn.text)
	_names("first map")
	var trip := QaStage.round_trip(app.board)
	_drag([trip[0], trip[1]])
	expect(app.laid() == 1 and app.road[app.board.between(trip[0], trip[1])], "a drag from a square to the next lays the stretch")
	expect(app.coach_step() == 2 and app.status.text == Clerk.COACH_RING and app.field_map.coach < 0, "the lesson goes on once a stretch is laid")
	expect(not app.undo_btn.disabled and not app.again_btn.disabled, "undo and start again wake up")
	_drag(trip.slice(1, 5))
	expect(app.laid() == 4 and app.coach_step() == 3 and app.status.text == Clerk.COACH_STONE, "one drag through four squares more lays three stretches; the lesson names the milestone")
	_invariants("first map, begun")
	_drag(trip.slice(4))
	expect(app.done and app.road == _answer(), "dragging the rest round finishes the road")
	expect(app.status.text == Clerk.HOME, "the clerk says so: %s" % app.status.text)
	expect(app.data["done"].get("0") == Save.ALONE and app.last_grade == Save.ALONE, "it is written down as finished without help")
	expect(app.next_btn.visible and app.next_btn.text == "Next field map" and not app.undo_btn.visible and not app.hint_btn.visible, "the way on is offered")
	expect(app.next_btn.has_focus(), "and has the keyboard's focus")
	expect(app.coach_step() == 0, "the lesson is over")
	for f in app.board.number.size():
		expect(app.field_map.bright[f] == 1.0, "field %d is in the sun" % f)
	_invariants("first map, finished")
	var before: Array = app.road.duplicate()
	_drag([trip[0], trip[1]])
	_tap(app.field_map.middle(trip[2]))
	app.on_hint()
	app.on_undo()
	expect(app.road == before and app.done, "a finished road is not changed by the finger, the hint or undo")
	app.on_next()
	expect(app.index == 1 and app.laid() == 0 and not app.done, "Next field map opens the next one")
	expect(app.coach_step() == 0 and app.status.text == Clerk.PROGRESS % [0, app.board.number.size()], "no lesson there; the line counts fields: %s" % app.status.text)
	await _frames(2)


## A square is tapped, then the one beside it: the stretch between them is laid, and the second stays chosen.
func test_taps() -> void:
	var trip := QaStage.round_trip(app.board)
	_tap(app.field_map.middle(trip[0]))
	expect(app.selected == trip[0] and app.laid() == 0 and app.status.text == Clerk.CHOSEN, "a tap chooses a square and the clerk asks for the one beside it")
	expect(app.field_map.buttons[trip[0]].accessibility_name.contains("chosen"), "the chosen square says so")
	_tap(app.field_map.middle(trip[0]))
	expect(app.selected == -1, "a second tap lets it go")
	var far := -1
	for c in app.board.w * app.board.h:
		if app.board.between(trip[0], c) < 0 and c != trip[0]:
			far = c
	_tap(app.field_map.middle(trip[0]))
	_tap(app.field_map.middle(far))
	expect(app.selected == far and app.laid() == 0, "a tap on a square that is not beside it chooses that one instead")
	_tap(app.field_map.middle(far))
	for k in trip.size():
		_tap(app.field_map.middle(trip[k]) + Vector2(3, -2))
		if k > 0 and k < trip.size() - 1:
			expect(app.selected == trip[k] and app.road[app.board.between(trip[k - 1], trip[k])], "tap %d lays the stretch to the square before" % k)
	expect(app.done and app.road == _answer(), "the whole road can be laid with taps")
	_invariants("second map, finished by taps")
	expect(app.selected == -1, "nothing stays chosen on a finished map")
	app.on_next()
	await _frames(2)


## The squares' own buttons, as keys and screen readers press them.
func test_keys() -> void:
	expect(app.index == 2, "the third map")
	var trip := QaStage.round_trip(app.board)
	var m = app.field_map
	for c in m.buttons.size():
		var b: Button = m.buttons[c]
		if c % app.board.w < app.board.w - 1:
			expect(b.get_node(b.focus_neighbor_right) == m.buttons[c + 1], "square %d: the right arrow goes to the next square" % c)
		if c >= app.board.w:
			expect(b.get_node(b.focus_neighbor_top) == m.buttons[c - app.board.w], "square %d: the up arrow goes to the square above" % c)
	for k in trip.size():
		m.buttons[trip[k]].pressed.emit()
	expect(app.done and app.road == _answer(), "the whole road can be laid with the squares' buttons")
	expect(app.next_btn.has_focus() and not m.buttons[trip[0]].has_focus(), "the finish moves focus from the map to Next field map")
	for b in m.buttons:
		expect(b.disabled, "a finished map's squares are at rest")
	var name: String = m.buttons[trip[0]].accessibility_name
	expect(name.contains("road") and not name.contains("no road"), "a square on the road says which ways it leaves: %s" % name)
	var empty := -1
	for c in app.board.w * app.board.h:
		if app.board.degrees(app.road)[c] == 0:
			empty = c
	if empty >= 0:
		expect(m.buttons[empty].accessibility_name.contains("no road"), "an empty square says so")
	var stones := 0
	for f in app.board.number.size():
		if app.board.number[f] >= 0:
			stones += 1
			expect(m.buttons[Parish.stone_square(app.board, f)].accessibility_name.contains("milestone %d" % app.board.number[f]), "field %d: its milestone is spoken" % f)
	expect(stones > 0, "the map has milestones")
	app.on_next()


func test_lifting() -> void:
	expect(app.index == 3 and app.laid() == 0, "the fourth map, empty")
	var m = app.field_map
	var w: int = app.board.w
	_drag([0, 1])
	_tap(m.middle(0))
	expect(app.laid() == 1 and app.selected == 0, "a tap on the middle of a square chooses it, also when the road passes there")
	_tap(m.middle(0) + Vector2(m.cell * (m.TAP_MIDDLE - 0.03), 0))
	expect(app.laid() == 1 and app.selected == -1, "anywhere near the middle")
	_tap(m.middle(0) + Vector2(m.cell * (m.TAP_MIDDLE + 0.03), m.cell * 0.1))
	expect(app.laid() == 0, "a tap on a laid stretch between two squares lifts it, from just outside the middle")
	_drag([0, 1])
	_tap(m.middle(1) + Vector2(-m.cell * 0.4, -m.cell * 0.05))
	expect(app.laid() == 0, "from either side of the border")
	_drag([0, 1])
	_tap((m.middle(0) + m.middle(1)) * 0.5)
	expect(app.laid() == 0, "and on the border itself")
	var says: String = load("res://scripts/guide_page.gd").STEPS[0][1]
	expect(says.contains("tap it between two squares"), "the help page says where to tap: %s" % says)
	_tap((m.middle(0) + m.middle(1)) * 0.5)
	expect(app.laid() == 0 and app.selected >= 0, "a tap between two squares with no stretch only chooses a square")
	_tap(m.middle(app.selected))
	_drag([0, 1, 2])
	_drag([2, 1])
	expect(app.laid() == 1 and app.road[app.board.between(0, 1)], "a drag back along a stretch lifts it")
	_drag([1, 0])
	expect(app.laid() == 0, "and the next one too")
	# a fast finger: from the first square straight to the third
	_drag_points([m.middle(0), m.middle(2)])
	expect(app.laid() == 2 and app.road[app.board.between(0, 1)] and app.road[app.board.between(1, 2)], "a drag that skips a square lays both stretches")
	app.on_again()
	# a fast finger across a corner: along the row first, then down
	m._gui_input(_button(m.middle(0), true))
	m._gui_input(_move(m.middle(w + 1)))
	m._gui_input(_button(m.middle(w + 1), false))
	expect(app.laid() == 2 and app.road[app.board.between(0, 1)] and app.road[app.board.between(1, w + 1)], "a drag to the square across the corner goes by the square beside")
	app.on_again()
	# a finger that trembles on the border between two squares
	var border: Vector2 = (m.middle(0) + m.middle(1)) * 0.5
	var points: Array = [m.middle(0)]
	for k in 12:
		points.append(border + Vector2(m.cell * 0.06 * (1 if k % 2 == 0 else -1), 0))
	points.append(m.middle(1))
	var steps: int = app.past.size()
	_drag_points(points)
	expect(app.laid() == 1 and app.past.size() == steps + 1, "a finger trembling on a border lays the stretch once (%d stretches, %d steps)" % [app.laid(), app.past.size() - steps])
	app.on_again()
	# no precision: a finger anywhere in the inner part of the squares does it, also outside the land
	_drag_points([m.middle(0) + Vector2(-0.3, 0.3) * m.cell, m.middle(1) + Vector2(0.3, -0.3) * m.cell])
	expect(app.laid() == 1, "a drag need not go through the middles of squares")
	_drag_points([m.middle(1), m.middle(1) + Vector2(0, -3.0) * m.cell])
	expect(app.laid() == 1, "a drag off the land lays nothing")
	expect(m.square_at(Vector2(-50, -50)) == 0 and m.square_at(m.size + Vector2(50, 50)) == app.board.w * app.board.h - 1, "a point off the land belongs to the nearest square")
	app.on_again()
	expect(app.laid() == 0, "start again")
	_invariants("fourth map")


func test_undo_and_again() -> void:
	var trip := QaStage.round_trip(app.board)
	expect(app.past.size() > 0, "steps are remembered")
	while not app.past.is_empty():
		app.on_undo()
	expect(app.undo_btn.disabled and app.again_btn.disabled and app.laid() == 0, "nothing to undo on an empty map")
	app.on_undo()
	app.on_again()
	expect(app.laid() == 0 and app.past.is_empty(), "undo and start again do nothing there")
	_drag(trip.slice(0, 4))
	var three: Array = app.road.duplicate()
	expect(app.laid() == 3 and app.past.size() == 3, "three stretches, three steps")
	app.on_undo()
	expect(app.laid() == 2 and not app.road[app.board.between(trip[2], trip[3])], "undo takes the last stretch back")
	_drag([trip[2], trip[3]])
	app.on_again()
	expect(app.laid() == 0 and not app.undo_btn.disabled, "start again clears the map, and undo is awake")
	app.on_undo()
	expect(app.road == three, "undo brings the road back after start again")
	for k in 305:
		app.on_stretch(trip[3], trip[4])
	expect(app.past.size() == 300, "300 steps are kept (%d)" % app.past.size())
	for k in 300:
		app.on_undo()
	expect(app.past.is_empty() and app.undo_btn.disabled, "and 300 can be undone")
	_invariants("undo")
	app.on_again()
	while not app.past.is_empty():
		app.on_undo()
	app.on_again()
	# a finished road: start again clears it for good, and the map stays written down as finished
	_drag(trip)
	expect(app.done, "finished again")
	app.on_again()
	expect(app.laid() == 0 and not app.done and app.past.is_empty(), "start again on a finished road cannot be undone")
	expect(not app.data["done"].has(str(app.index)) and not Save.read()["done"].has(str(app.index)), "and the map no longer counts as finished, here or in the saved game")
	expect(app.next_map() != -1 and app.coach_step() == 0, "it is a map still to do, and the first lesson does not come back")
	expect(app.status.text == Clerk.PROGRESS % [0, app.board.number.size()], "the line counts again")
	_invariants("after a finished road is cleared")


func test_hint() -> void:
	app.open_map(5)
	expect(app.laid() == 0 and app.pointing == -1 and not app.hint_btn.on, "a fresh map, no hint showing")
	app.on_hint()
	var e: int = app.pointing
	expect(e >= 0 and app.board.answer[e] == Rules.ON and app.laid() == 0, "the first press shows a stretch of the road and lays nothing")
	expect(int(app.hint["why"]) > 0 and app.status.text == Clerk.REASONS[int(app.hint["why"])], "the status line says why: %s" % app.status.text)
	expect(app.hint_btn.on and app.field_map.pointing == e, "the map shows it")
	expect(not app.data["helped"].has("5"), "showing is not helping")
	var named := 0
	for b in app.field_map.buttons:
		if b.accessibility_name.contains("the hint points here"):
			named += 1
	expect(named == 2, "the two squares of the stretch say that the hint points at them (%d)" % named)
	app.on_hint()
	expect(app.road[e] and app.laid() == 1 and app.pointing == -1, "the second press lays it")
	expect(app.data["helped"].has("5"), "and the road counts as helped")
	expect(app.last_hint.get("edge") == e, "the last hint is kept for the help page")
	app.on_undo()
	expect(app.laid() == 0 and not app.data["helped"].has("5"), "undo takes the stretch and the help back")
	# a move of the player's clears a hint that is showing
	app.on_hint()
	var other := -1
	for k in app.board.ne:
		if app.board.answer[k] == Rules.ON and k != app.pointing:
			other = k
	app.on_stretch(app.board.ends[other].x, app.board.ends[other].y)
	expect(app.pointing == -1 and app.status.text != Clerk.REASONS[3] or app.pointing == -1, "a move clears the hint")
	# the hint alone finishes the road, and every reason it gives is one of rules.gd's
	var guard := 0
	while not app.done and guard < 200:
		app.on_hint()
		expect(app.pointing >= 0 and Clerk.reason(app.hint) == app.status.text and app.status.text != "", "hint %d: a stretch and its sentence" % guard)
		expect(int(app.hint["why"]) in [0, Rules.R_CELL, Rules.R_GATES, Rules.R_INNER_ALL, Rules.R_TRY_ON], "hint %d: a reason that lays a stretch (%d)" % [guard, int(app.hint["why"])])
		app.on_hint()
		guard += 1
	expect(app.done and app.road == _answer(), "the hint alone finishes the road")
	expect(app.last_grade == Save.HELPED and app.data["done"].get("5") == Save.HELPED and app.status.text == Clerk.HOME_HELPED, "finished with help: %s" % app.status.text)
	expect(not app.data["helped"].has("5"), "the mark of help moves to the finished road")
	_invariants("hint")


func test_wrong() -> void:
	app.open_map(40)
	var trip := QaStage.round_trip(app.board)
	_drag(trip.slice(0, 4))
	var wrong := -1
	for e in app.board.ne:
		if app.board.answer[e] != Rules.ON:
			wrong = e
			break
	app.on_stretch(app.board.ends[wrong].x, app.board.ends[wrong].y)
	expect(app.road[wrong], "a stretch that is not part of the road is laid all the same: nothing is refused")
	app.on_hint()
	expect(app.pointing == wrong and app.hint.get("wrong") == true, "the hint points at the wrong stretch first")
	expect(app.status.text == Clerk.WRONG, "and says so: %s" % app.status.text)
	app.on_hint()
	expect(not app.road[wrong] and app.laid() == 3 and app.data["helped"].has("40"), "asked again, the hint lifts it")
	app.on_hint()
	expect(app.pointing >= 0 and app.board.answer[app.pointing] == Rules.ON and not app.hint.get("wrong"), "then it goes on with the road")
	_invariants("wrong stretch")


func test_problems() -> void:
	app.open_map(6)
	var b = app.board
	expect(app.trouble.is_empty(), "an empty map has no problem")
	# a fork: three stretches at one square
	var mid: int = b.w + 1
	app.on_stretch(mid, mid - 1)
	app.on_stretch(mid, mid + 1)
	expect(not "fork" in _kinds(), "two stretches at a square are no fork")
	app.on_stretch(mid, mid - b.w)
	expect("fork" in _kinds(), "three are")
	var fork: Dictionary = app.trouble.filter(func(t: Dictionary) -> bool: return t["kind"] == "fork")[0]
	expect(fork["squares"] == [mid] and app.field_map.trouble == app.trouble, "the map marks that square")
	expect(app.status.text in Clerk.TROUBLE.values().map(func(s: String) -> String: return I18n.t(s)), "the status line names a problem: %s" % app.status.text)
	expect(app.status.text == Clerk.TROUBLE[app.trouble[0]["kind"]], "it is the first one shown")
	expect(app.field_map.buttons[mid].accessibility_name.contains("marked"), "the square says that it is marked")
	expect(not app.done and app.laid() == 3, "and nothing was refused")
	app.on_undo()
	expect(not "fork" in _kinds(), "undo mends it")
	app.on_again()
	# a ring closed too early
	for pair in [[0, 1], [1, b.w + 1], [b.w + 1, b.w], [b.w, 0]]:
		app.on_stretch(pair[0], pair[1])
	expect(not app.done and not app.trouble.is_empty(), "a small closed ring is a problem")
	expect(_kinds().any(func(k: String) -> bool: return k in ["ring", "missed", "under", "facing", "gates", "count"]), "of a kind the clerk can name: %s" % str(_kinds()))
	expect(app.status.text == Clerk.TROUBLE[app.trouble[0]["kind"]], "and does: %s" % app.status.text)
	_invariants("ring")
	app.on_again()
	# every kind, on maps searched for one: each is said with its own sentence
	var seen := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in [0, 7, 33, 64, 95, 126, 157, 179]:
		app.open_map(i)
		b = app.board
		for _round in 60:
			app.on_again()
			for _k in rng.randi_range(4, 14):
				var e := rng.randi_range(0, b.ne - 1)
				app.on_stretch(b.ends[e].x, b.ends[e].y)
				for t in app.trouble:
					seen[t["kind"]] = true
					expect(Clerk.TROUBLE.has(t["kind"]) and not t["squares"].is_empty(), "map %d: a %s is said and shown" % [i, t["kind"]])
					for c in t["squares"]:
						expect(c >= 0 and c < b.w * b.h, "map %d: its squares are on the map" % i)
		app.on_again()
	for kind in ["fork", "gates", "count", "ring"]:
		expect(seen.has(kind), "random roads ran into a %s" % kind)
	# one closed ring that is not the answer is named more exactly
	app.open_map(0)
	b = app.board
	var found := {}
	for c in b.w * b.h:
		if c % b.w == b.w - 1 or c / b.w == b.h - 1:
			continue
		app.on_again()
		for pair in [[c, c + 1], [c + 1, c + b.w + 1], [c + b.w + 1, c + b.w], [c + b.w, c]]:
			app.on_stretch(pair[0], pair[1])
		for t in app.trouble:
			found[t["kind"]] = true
		if app.trouble.size() == 1 and app.trouble[0]["kind"] in ["missed", "under", "facing"]:
			var deg: PackedInt32Array = b.degrees(app.road)
			match app.trouble[0]["kind"]:
				"missed":
					expect(b.count_in(b.field[app.trouble[0]["squares"][0]], deg) == 0, "the field marked as missed has no road")
				"under":
					var f: int = b.field[app.trouble[0]["squares"][0]]
					expect(b.count_in(f, deg) < b.number[f], "the field marked as short is short of its number")
				"facing":
					var s: Array = app.trouble[0]["squares"]
					expect(deg[s[0]] == 0 and deg[s[1]] == 0 and b.field[s[0]] != b.field[s[1]] and b.between(s[0], s[1]) >= 0, "the two squares marked face each other across a hedge, both empty")
	expect(found.has("missed") or found.has("under") or found.has("facing"), "a lone ring that is not the road is named more exactly: %s" % str(found.keys()))
	app.on_again()


func test_kept() -> void:
	app.open_map(7)
	var trip := QaStage.round_trip(app.board)
	_drag(trip.slice(0, 6))
	var left: Array = app.road.duplicate()
	app.on_hint()
	app.on_hint()
	var helped: Array = app.road.duplicate()
	app.open_map(8)
	expect(app.index == 8 and app.laid() == 0, "another map is empty")
	_drag(QaStage.round_trip(app.board).slice(0, 3))
	app.open_map(7)
	expect(app.road == helped and app.road != left and app.data["helped"].has("7"), "coming back, the road and its help are as they were left")
	expect(app.past.is_empty(), "the steps of an earlier visit are gone")
	app.open_map(8)
	expect(app.laid() == 2, "the other map too")
	app.open_map(7)
	await _fresh()
	expect(app.index == 7 and app.road == helped and not app.done, "started again, the game opens the map that was open, with its road")
	expect(app.data["done"].has("1") and app.data["done"].get("5") == Save.HELPED and not app.data["done"].has("0"), "and knows which roads are finished: not the one that was started again")
	for key in app.data["done"]:
		expect(Parish.board(int(key)).is_done(Save.road(app.data["roads"].get(key), int(key))), "map %s counts as finished and its stored road is a finished road" % key)
	_invariants("after a new start")
	# the parish map shows the roads as they stand
	app.pages.open_parish()
	await _frames(3)
	var plot = app.page_layer.find_child("Plot_7", true, false)
	expect(plot != null and plot.road == app.road and plot.here and not plot.finished, "the open map's plot shows its road")
	var done_plot = app.page_layer.find_child("Plot_1", true, false)
	expect(done_plot != null and done_plot.finished and done_plot.accessibility_name.contains("road finished"), "a finished map's plot has its tick: %s" % done_plot.accessibility_name)
	expect(app.page_layer.find_child("Plot_179", true, false).accessibility_name == "Far Acres 30, no road yet", "every plot is named")
	# one source: the heading's count, the ticks and the spoken state agree, also for a map that was started again
	for p in Parish.PARISHES.size():
		var ticks := 0
		var spoken := 0
		for k in Parish.EACH:
			var pl = app.page_layer.find_child("Plot_%d" % (p * Parish.EACH + k), true, false)
			ticks += 1 if pl.finished else 0
			spoken += 1 if pl.accessibility_name.ends_with("road finished") else 0
			expect(pl.finished == app.data["done"].has(str(p * Parish.EACH + k)), "plot %d: its tick is what the saved game says" % (p * Parish.EACH + k))
		var head: Label = app.page_layer.find_child("Parish_%d" % p, true, false)
		expect(head.text.ends_with("· %d\u00a0/\u00a030" % ticks) and spoken == ticks, "parish %d: the heading counts its ticks (%s, %d ticks, %d spoken)" % [p, head.text, ticks, spoken])
	expect(not app.page_layer.find_child("Plot_0", true, false).finished and not app.data["done"].has("0") and int(app.data["finished"]) > app.data["done"].size(), "the first map was started again after it was finished: no tick, and not counted")
	app.pages.close()


## One drag through the window itself, as a phone would send it: the map hears it, and nothing else eats it.
func test_real_input() -> void:
	app.open_map(9)
	await _frames(3)
	var m = app.field_map
	var xf: Transform2D = m.get_global_transform_with_canvas()
	var to_window: Transform2D = root.get_final_transform()
	var a: Vector2 = to_window * (xf * m.middle(0))
	var c: Vector2 = to_window * (xf * m.middle(1))
	var down := _button(a, true)
	down.global_position = a
	root.push_input(down)
	for t in [0.3, 0.6, 1.0]:
		var mv := _move(a.lerp(c, t))
		mv.global_position = a.lerp(c, t)
		root.push_input(mv)
	var up := _button(c, false)
	up.global_position = c
	root.push_input(up)
	await _frames(2)
	expect(app.laid() == 1 and app.road[app.board.between(0, 1)], "a drag sent through the window lays the stretch (%d laid)" % app.laid())
	app.on_again()


## Closing a page shows the map as it is: no stretch draws itself again. (pages.close() once called
## render(false), and false is stretch 0.)
func test_page_close_is_quiet() -> void:
	app.open_map(12)
	app.on_stretch(0, 1)
	expect(app.road[0], "stretch 0 is laid")
	app.instant = false
	app.motion.reduced_motion = false
	app.render()
	app.field_map._grow.clear()
	for opener in [app.pages.open_menu, app.pages.open_help, app.pages.open_parish]:
		opener.call()
		app.pages.close()
		expect(app.field_map._grow.is_empty(), "after a page closes nothing draws itself again")
		expect(app.field_map.road == app.road and app.laid() == 1, "and the road is as it was")
	for file in ["pages.gd", "parish_page.gd", "guide_page.gd", "main.gd", "qa_stage.gd"]:
		expect(not FileAccess.get_file_as_string("res://scripts/" + file).contains("render(false)") and not FileAccess.get_file_as_string("res://scripts/" + file).contains("render(true)"), "%s gives render() a stretch or nothing, never true or false" % file)
	app.instant = true
	app.on_again()


func test_cart() -> void:
	app.open_map(10)
	var trip := QaStage.round_trip(app.board)
	var m = app.field_map
	# motion allowed (as on a phone): the cart drives, and the fields brighten as it reaches them
	app.instant = false
	app.motion.reduced_motion = false
	for k in trip.size() - 1:
		app.on_stretch(trip[k], trip[k + 1])
	expect(app.done and m.driving(), "with motion allowed the cart sets out")
	expect(m.locked and Array(m.bright).count(1.0) < m.bright.size(), "the fields are not all bright yet")
	m._process(0.4)
	var some := Array(m.bright).count(1.0)
	expect(m.driving() and some > 0 and some <= m.bright.size(), "part of the way round, some fields are bright (%d)" % some)
	m._process(0.5)
	m._process(0.5)
	expect(not m.driving() and Array(m.bright).count(1.0) == m.bright.size(), "after about 1.2 s the cart is home and every field is bright")
	# reduced motion: no cart, the fields brighten at once
	app.on_again()
	app.motion.reduced_motion = true
	for k in trip.size() - 1:
		app.on_stretch(trip[k], trip[k + 1])
	expect(app.done and not m.driving() and Array(m.bright).count(1.0) == m.bright.size(), "with reduced motion there is no cart and the fields brighten at once")
	expect(not m.is_processing(), "and nothing keeps moving")
	app.motion.reduced_motion = false
	app.instant = true
	app.on_again()
	app.render()


func test_random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var moves := 0
	var finished := 0
	for i in [11, 45, 75, 105, 135, 165]:
		app.open_map(i)
		var b = app.board
		var trip := QaStage.round_trip(b)
		for step in 500:
			var roll := rng.randf()
			if roll < 0.40:
				var e := rng.randi_range(0, b.ne - 1)
				app.on_stretch(b.ends[e].x, b.ends[e].y)
			elif roll < 0.55:
				app.field_map.buttons[rng.randi_range(0, b.w * b.h - 1)].pressed.emit()
			elif roll < 0.67:
				var from := rng.randi_range(0, b.w * b.h - 1)
				var to := rng.randi_range(0, b.w * b.h - 1)
				_drag_points([app.field_map.middle(from), app.field_map.middle(to)])
			elif roll < 0.72:
				_tap(Vector2(rng.randf() * app.field_map.size.x, rng.randf() * app.field_map.size.y))
			elif roll < 0.84:
				app.on_undo()
			elif roll < 0.86:
				app.on_again()
			elif roll < 0.97:
				app.on_hint()
			elif roll < 0.985:
				app.on_stretch(0, b.w * b.h - 1)  # no stretch joins these: nothing happens
				app.on_choose(-1)
				app.on_choose(b.w * b.h)
			else:
				# now and then the whole road, to pass through the finished state too
				app.on_again()
				for k in trip.size() - 1:
					app.on_stretch(trip[k], trip[k + 1])
				finished += 1 if app.done else 0
				_invariants("map %d step %d, finished" % [i, step])
				app.on_again()
			moves += 1
			_invariants("map %d step %d" % [i, step])
			if step % 100 == 0:
				_names("map %d step %d" % [i, step])
	expect(moves == 3000, "3,000 random moves were made (%d)" % moves)
	expect(finished > 5, "and some roads were finished on the way (%d)" % finished)


func test_every_map() -> void:
	for i in Parish.count():
		app.open_map(i)
		_names("map %d" % i)
		expect(app.place_btn.text == "%s · %d" % [Parish.PARISHES[i / 30], i % 30 + 1], "map %d is named %s" % [i, app.place_btn.text])


## When every road is finished, the way on is the parish map.
func test_last_map() -> void:
	app.open_map(179)
	for i in Parish.count():
		app.data["done"][str(i)] = Save.ALONE
	app.data["done"].erase("179")
	expect(app.next_map() == 179 or app.next_map() == -1, "only this map is left")
	var trip := QaStage.round_trip(app.board)
	for k in trip.size() - 1:
		app.on_stretch(trip[k], trip[k + 1])
	expect(app.done and app.next_map() == -1 and app.next_btn.text == "All field maps", "after the last road the button leads to all field maps")
	app.on_next()
	await _frames(3)
	expect(app.pages.is_open() and app.pages.open_name == "ParishPage", "and opens the parish map")
	app.pages.close()
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.contains("review.maybe_request_review(RELEASE, done)") and main_src.find("at_rest()") < main_src.find("var i := next_map()"), "leaving a finished road is where the review request may come")
