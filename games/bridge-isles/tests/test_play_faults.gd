extends "res://tests/base.gd"
## One check per fault a review found in play: walkers after a daily board, water between
## side-by-side islands, canceled or paused fingers, Undo after a reopened board, holds on double
## bridges, walkers on every built pair, a refused crossing and the next Hint, focus after Next,
## crossing points, key B with a neighbor in focus, the wording of the hint sentences, yesterday's
## daily board, and the focus neighbors of the islands.


func run() -> void:
	await _walkers_after_daily()
	await _side_by_side()
	await _cancel_and_pause()
	await _reopened_board()
	await _hold_on_double_bridge()
	_walkers_on_boards()
	await _refused_crossing_then_hint()
	await _focus_after_next()
	await _crossing_point()
	await _key_b()
	_hint_sentences()
	await _yesterday_daily()
	await _focus_neighbors()


func _mouse(sea: Node, at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	if canceled:
		ev.set("canceled", true)
	sea._gui_input(ev)


func _drag(sea: Node, at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	sea._gui_input(ev)


## (1) Walkers of an open board never point at pairs of another board.
func _walkers_after_daily() -> void:
	clean()
	var g := await open_game()
	g.open_daily()
	await settle(2)
	solve_by_drawing(g)
	g._next()
	await settle(2)
	g.open_board(480)
	solve_by_drawing(g)
	g.open_daily()
	await settle(2)
	var valid := true
	for w in g.sea._walkers:
		var e := int(w["edge"])
		if e >= g.level["edges"].size() or Rules.BUILT[int(g.state["entries"][e])] == 0:
			valid = false
	expect(valid, "(1) after an Expert board the daily board's walkers are its own valid pairs")
	var free := free_edge(g.level, g.state["entries"])
	if free >= 0:
		g._join(free)
	expect(g.in_daily(), "(1) drawing on the daily board after that raises no error")
	await close_game(g)


## (2) The water between two side-by-side islands on board 1 is water: a hold builds a buoy, a tap builds.
func _side_by_side() -> void:
	clean()
	var idx := -1
	var pair := -1
	for index in range(0, Boards.FIRST[1]):
		var level := Boards.make(index)
		for e in level["edges"].size():
			var a: Array = level["nodes"][level["edges"][e][0]]
			var b: Array = level["nodes"][level["edges"][e][1]]
			if absi(a[0] - b[0]) + absi(a[1] - b[1]) == 1 and idx < 0:
				idx = index
				pair = e
	var g := await open_game(Vector2i(375, 667))
	g.open_board(idx)
	await settle(4)
	var e := pair
	var a := int(g.level["edges"][e][0])
	var b := int(g.level["edges"][e][1])
	var mid: Vector2 = (g.sea.point(a) + g.sea.point(b)) * 0.5
	expect(g.sea.island_at(mid) == -1 and g.sea.edge_at(mid) == e, "(2) the water between side-by-side islands is water, and it is their pair")
	_mouse(g.sea, mid, true)
	g.sea._process(0.5)
	_mouse(g.sea, mid, false)
	var buoy := int(g.state["entries"][e]) == Rules.CLOSED
	_mouse(g.sea, mid, true)
	_mouse(g.sea, mid, false)
	expect(buoy and int(g.state["entries"][e]) == 1, "(2) a hold sets a buoy, a tap then builds")
	await close_game(g)


## (3) A canceled release or a paused app with a finger down changes nothing.
func _cancel_and_pause() -> void:
	clean()
	var g := await open_game()
	g.open_board(0)
	await settle(3)
	var e := free_edge(g.level, g.state["entries"])
	var a := int(g.level["edges"][e][0])
	var b := int(g.level["edges"][e][1])
	var before: Array = g.state["entries"].duplicate()
	_mouse(g.sea, g.sea.point(a), true)
	_mouse(g.sea, g.sea.point(b), false, true)
	_mouse(g.sea, g.sea.point(b), false)
	expect(g.state["entries"] == before, "(3) a canceled release changes nothing")
	_mouse(g.sea, g.sea.point(a), true)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	g.sea.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_mouse(g.sea, g.sea.point(b), false)
	expect(g.state["entries"] == before, "(3) a paused app or a lost focus with a finger down changes nothing")
	await close_game(g)


## (4) A solved board, Next, then the same board again: blank, Undo disabled.
func _reopened_board() -> void:
	clean()
	var g := await open_game()
	g.open_board(0)
	solve_by_drawing(g)
	g._next()
	await settle(2)
	g.open_board(0)
	await settle(2)
	expect(g.state["entries"] == Rules.blank(g.level) and g.undo_button.disabled, "(4) a reopened solved board is blank and Undo is off")
	await close_game(g)


## (5) A hold on a double bridge changes nothing.
func _hold_on_double_bridge() -> void:
	clean()
	expect(Rules.with_buoy(2) == 2, "(5) with_buoy keeps two bridges")
	var g := await open_game()
	var e := -1
	for index in range(0, Boards.COUNT, 9):
		var sol: Array = Boards.solution(index)
		var pick: int = sol.find(2)
		if pick >= 0:
			g.open_board(index)
			e = pick
			break
	expect(e >= 0, "(5) a board has a pair with two bridges")
	if e < 0:
		await close_game(g)
		return
	await settle(3)
	g._join(e)
	g._join(e)
	var before: Array = g.state["entries"].duplicate()
	var mid: Vector2 = (g.sea.point(int(g.level["edges"][e][0])) + g.sea.point(int(g.level["edges"][e][1]))) * 0.5
	_mouse(g.sea, mid, true)
	g.sea._process(0.5)
	_mouse(g.sea, mid, false)
	expect(g.state["entries"] == before, "(5) a hold on a double bridge changes nothing")
	await close_game(g)


## (6) On 30 boards every built pair has exactly one walker when the board is solved.
func _walkers_on_boards() -> void:
	clean()
	var failures_seen := []
	var g_index := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(375, 667)
	root.add_child(g)
	# Synchronous: the scene is not drawn here, so the walkers are read after each solve.
	for k in 30:
		var index := k * 31
		g.open_board(index)
		solve_by_drawing(g)
		var built := []
		for e in g.state["entries"].size():
			if Rules.BUILT[int(g.state["entries"][e])] > 0:
				built.append(e)
		var walked := []
		for w in g.sea._walkers:
			walked.append(int(w["edge"]))
		walked.sort()
		if walked != built:
			failures_seen.append(index)
	expect(failures_seen.is_empty(), "(6) every built pair has exactly one walker on 30 boards (%s)" % str(failures_seen.slice(0, 5)))
	g.queue_free()


## (7) After a refused crossing, the next Hint press shows the place and does not play.
func _refused_crossing_then_hint() -> void:
	clean()
	var idx := -1
	var f := -1
	var e := -1
	for index in range(Boards.FIRST[1], Boards.COUNT):
		var level := Boards.make(index)
		var crossed := Rules.crossings(level)
		for pair in crossed.size():
			if not crossed[pair].is_empty() and idx < 0:
				idx = index
				f = pair
				e = crossed[pair][0]
	var g := await open_game()
	g.open_board(idx)
	g._set_entry(f, 1)
	g._join(e)
	expect(say(g) == "Another bridge is in the way.", "(7) a crossing bridge is refused with its sentence")
	var before: Array = g.state["entries"].duplicate()
	g.hint_button.pressed.emit()
	expect(g.state["entries"] == before and not g.sea.hint_cells.is_empty(), "(7) the next Hint press shows the place and changes nothing")
	await close_game(g)


## (8) After Next with the Next key in focus, the focus is on an island.
func _focus_after_next() -> void:
	clean()
	var g := await open_game()
	g.open_board(0)
	solve_by_drawing(g)
	await settle(2)
	g.next_button.grab_focus()
	g._next()
	await settle(3)
	var owner := g.get_viewport().gui_get_focus_owner()
	expect(owner != null and str(owner.name).begins_with("Island"), "(8) after Next the focus is on an island")
	await close_game(g)


## (9) At the crossing point of two open pairs there is no pair (-1); on a built bridge it is that bridge.
func _crossing_point() -> void:
	clean()
	var idx := -1
	var f := -1
	var e := -1
	for index in range(Boards.FIRST[1], Boards.COUNT):
		var level := Boards.make(index)
		var crossed := Rules.crossings(level)
		for pair in crossed.size():
			if not crossed[pair].is_empty() and idx < 0:
				idx = index
				f = pair
				e = crossed[pair][0]
	var g := await open_game()
	g.open_board(idx)
	await settle(3)
	var lv: Dictionary = g.level
	var p: Variant = Geometry2D.segment_intersects_segment(g.sea.point(lv["edges"][e][0]), g.sea.point(lv["edges"][e][1]), g.sea.point(lv["edges"][f][0]), g.sea.point(lv["edges"][f][1]))
	expect(p != null, "(9) the two pairs cross on the screen")
	if p == null:
		await close_game(g)
		return
	expect(g.sea.edge_at(p) == -1, "(9) at the crossing of two open pairs there is no pair")
	g._set_entry(e, 1)
	await settle(2)
	expect(g.sea.edge_at(p) == e, "(9) on a built bridge at the crossing, it is that bridge")
	await close_game(g)


## (10) Key B with an island chosen and its neighbor in focus sets and removes the buoy; island
## descriptions name each neighbor.
func _key_b() -> void:
	clean()
	var g := await open_game()
	g.open_board(0)
	await settle(3)
	var e := free_edge(g.level, g.state["entries"])
	var a := int(g.level["edges"][e][0])
	var b := int(g.level["edges"][e][1])
	g.sea.choose(a)
	g.sea.isles[b].grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_B
	key.physical_keycode = KEY_B
	key.pressed = true
	g._unhandled_key_input(key)
	var on := int(g.state["entries"][e]) == Rules.CLOSED
	g.sea.choose(a)
	g.sea.isles[b].grab_focus()
	g._unhandled_key_input(key)
	expect(on and int(g.state["entries"][e]) == 0, "(10) key B sets the buoy and removes it again")
	var said := str(g.sea.isles[a].accessibility_description)
	expect(said.contains("island %d" % int(g.level["clues"][b])), "(10) the island description names its neighbor (%s)" % said)
	await close_game(g)


## (11) Hint sentences: a second-bridge buoy and a several-pair "some" step use their own sentences.
func _hint_sentences() -> void:
	clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var close2 := false
	var some_many := false
	for index in range(Boards.FIRST[1], Boards.COUNT):
		var level := Boards.make(index)
		var solution: Array = Boards.solution(index)
		for k in 40:
			var entries := []
			var share := rng.randf()
			for e in solution.size():
				entries.append(int(solution[e]) if rng.randf() < share else 0)
			var step := Logic.next_step(level, entries)
			if step.is_empty():
				continue
			if step["rule"] == "close" and step["limit"].values().size() == 1 and step["limit"].values()[0] == 1 and Rules.BUILT[int(entries[step["limit"].keys()[0]])] == 1:
				var hint := Hints.next_hint(level, entries, solution)
				close2 = close2 or hint["text"].contains("second bridge")
			if step["rule"] == "some" and step["add"].size() > 1:
				var hint := Hints.next_hint(level, entries, solution)
				some_many = some_many or hint["text"] == "Its other neighbors cannot take enough bridges. Build where the hint points."
	expect(close2, "(11) a buoy that allows one bridge on a pair with one says a second bridge")
	expect(some_many, "(11) a several-pair step says Build where the hint points.")


## (12) With yesterday's daily board open, the menu offers today's board.
func _yesterday_daily() -> void:
	clean()
	var yesterday := Time.get_date_string_from_unix_time(Time.get_unix_time_from_system() - 86400)
	DailyBoard.save(yesterday, true, Progress.daily_state(Boards.day_index(yesterday)))
	var g := await open_game()
	g.sheets.open_menu()
	await settle(2)
	expect(not g.in_daily() and sheet_node(g, "DailyKey") != null, "(12) with yesterday's daily open the menu offers today's board")
	await close_game(g)
	DailyBoard.clear_all()


## Focus neighbors: each island's arrow keys go to the island that a pair joins it to.
func _focus_neighbors() -> void:
	clean()
	var sides := {Vector2i.UP: SIDE_TOP, Vector2i.RIGHT: SIDE_RIGHT, Vector2i.DOWN: SIDE_BOTTOM, Vector2i.LEFT: SIDE_LEFT}
	var g := await open_game()
	var bad := []
	for index in range(0, Boards.COUNT, 48):
		g.open_board(index)
		await settle(2)
		for i in g.sea.isles.size():
			for way in g.sea._ways[i]:
				var there := Rules.other_end(g.level, g.sea._ways[i][way], i)
				var node: Node = g.sea.isles[i].get_node_or_null(g.sea.isles[i].get_focus_neighbor(sides[way]))
				if node != g.sea.isles[there]:
					bad.append(index)
	expect(bad.is_empty(), "focus neighbors point at the island of the pair on 20 boards (%s)" % str(bad.slice(0, 5)))
	await close_game(g)
