extends "res://tests/base.gd"
## Playing on the real scene with a finger: the first sign, drawing, sliding back, taps, wrong taps,
## a quick finger, Undo, moving between boards, restarting the app.


func _spot(g: Node, dot: int) -> Vector2:
	return g.plate.global_position + g.plate.spot(dot)


## Draws along the tubes themselves, as a careful finger does, `off` points beside them.
func _draw_way(g: Node, dots: Array, off: float = 0.0, land: bool = true, lift: bool = true) -> void:
	if land:
		await finger(_spot(g, dots[0]), 1)
	for k in range(1, dots.size()):
		var number := Rules.line(g.level, dots[k - 1], dots[k])
		if number < 0:
			number = Rules.line(g.level, dots[k], dots[k - 1])
		var run: PackedVector2Array = g.plate._runs[number].duplicate()
		if g.level["edges"][number][0] != dots[k - 1]:
			run.reverse()
		for share in [0.2, 0.4, 0.6, 0.8, 1.0]:
			var part := Tubes.part(run, share)
			var side := (part[-1] - part[-2]).normalized().orthogonal() * off
			await finger(g.plate.global_position + part[-1] + side, 2)
	if lift:
		await finger(_spot(g, dots[-1]), 0)


func run() -> void:
	var g := await open_game()
	await _first_sign(g)
	await _every_kind(g)
	await _back_and_fast(g)
	_wrong_taps(g)
	_lost(g)
	await _moving(g)


func _first_sign(g: Node) -> void:
	expect(int(g.state["level"]) == Boards.START and g.cells.size() == 9, "a new player is at the first sign at once")
	expect(not g.sheets.is_open() and not g.next_button.visible, "with nothing in the way")
	expect(g.plate.coach_dot == g.level["path"][0] and say(g).begins_with("Put your finger"), "a pointer rests on a dot one can start from")
	var way: Array = g.level["path"]
	await _draw_way(g, way.slice(0, 3))
	expect(g.state["path"] == way.slice(0, 3) and say(g).begins_with("Light every line once"), "a finger along two lines lights two lines (%s)" % str(g.state["path"]))
	expect(g.plate.coach_dot == -1 and Progress.load_saved()["path"] == g.state["path"], "the pointer leaves, the path is saved")
	await _draw_way(g, way.slice(2, 5))
	expect(g.state["path"] == way.slice(0, 5), "the finger may lift and go on")
	expect(say(g).begins_with("Slide back"), "then the page says how to go back")
	await _draw_way(g, way.slice(4))
	expect(g.is_solved() and g.next_button.visible and not g.hint_button.visible, "all lines lit: the board offers Next")
	expect(g.progress_label.text == "Every line is lit" and g.plate.solved, "and the sign comes on")
	expect(g.status_label.accessibility_name.begins_with("Every line is lit"), "a screen reader hears it")
	expect(Progress.is_done(g.state, Boards.START) and Milestones.solved_count() == 1, "it counts once")
	g.cells[0].pressed.emit()
	expect(g.is_solved(), "a tap does not break a finished sign")
	var rounds: int = g._review.completions()
	g._undo()
	expect(not g.is_solved() and not g.plate.solved and g.hint_button.visible, "Undo puts the last line out")
	g.reach(way[-1])
	expect(g.is_solved() and Milestones.solved_count() == 1 and g._review.completions() == rounds, "lighting it again counts no second time")
	g._next()
	await settle(2)
	expect(int(g.state["level"]) == HOUSE and say(g).begins_with("Where you start matters"), "Next opens the second sign, which teaches the start")


## One stroke, a little beside the tubes, does boards of every book.
func _every_kind(g: Node) -> void:
	for index in [HOUSE, 201, 229, 230, 329, 330, 429, 430, 529, 530, 560, 629, 0, 189]:
		g.open_board(index)
		await settle(24)
		g._restart()
		await _draw_way(g, g.level["path"], 7.0)
		expect(g.is_solved(), "board %d is done in one stroke (%s of %s)" % [index, str(g.state["path"]), str(g.level["path"])])


func _back_and_fast(g: Node) -> void:
	g.open_board(230)
	await settle(24)
	g._restart()
	var steps: int = g.history.size()
	var way: Array = g.level["path"]
	await _draw_way(g, way.slice(0, 4), 0.0, true, false)
	expect(g.state["path"] == way.slice(0, 4), "three lines are lit")
	await _draw_way(g, [way[3], way[2], way[1]], 0.0, false, true)
	expect(g.state["path"] == way.slice(0, 2) and g.history.size() == steps + 2, "sliding back puts two of them out, like Undo (%s)" % str(g.state["path"]))
	expect(Progress.load_saved()["path"] == g.state["path"], "and that is saved")
	# A straight line in one jump: the dots under a quick finger must not be missed.
	g.open_board(HOUSE)
	await settle(24)
	g._restart()
	var a := _far_pair(g)
	await finger(_spot(g, a[0]), 1)
	await finger(_spot(g, a[1]), 2)
	expect(g.state["path"] == a, "one jump along a line takes it")
	await finger(g.plate.global_position + Vector2(-40, -40), 2)
	await finger(g.plate.global_position + Vector2(-40, -40), 0)
	expect(g.plate._finger == Vector2.INF, "a finger that leaves the wall ends its line")
	g._restart()
	await finger(_spot(g, a[0]), 1)
	await finger(_spot(g, a[1]), 2)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(Progress.load_saved()["path"] == a, "a line is saved when the app is put away under the finger")
	await finger(_spot(g, a[1]), 0)


func _far_pair(g: Node) -> Array:
	for e in g.level["edges"]:
		if is_zero_approx(e[3]):
			return [e[0], e[1]]
	return []


func _wrong_taps(g: Node) -> void:
	var cases := {"none": "No line joins these two dots.", "lit": "That line is lit already.", "against": "That line only goes the other way."}
	for index in [HOUSE, 530, 531, 532, 533, 534, 540]:
		g.open_board(index)
		g._restart()
		var way: Array = g.level["path"]
		for size in range(2, way.size()):
			for dot in g.level["points"].size():
				var path := way.slice(0, size)
				var bar := Rules.barred(g.level, Rules.left(g.level, path), path[-1], dot)
				if bar == "" or dot == path[-1] or dot == path[-2] or not cases.has(bar):
					continue
				g._restart()
				Qa.draw(g, path)
				g.cells[dot].pressed.emit()
				expect(g.state["path"] == path and say(g) == cases[bar], "a tap that cannot be is named: %s" % bar)
				cases.erase(bar)
	expect(cases.is_empty(), "all three kinds were tried (left: %s)" % str(cases.keys()))
	g._restart()
	g.reach(0)
	g.reach(g.level["points"].size() - 1)
	expect(g.state["path"].size() <= 2, "with one dot chosen another start may be chosen")
	g._restart()


func _lost(g: Node) -> void:
	g.open_board(STUCK)
	g._restart()
	Qa.draw(g, Qa.stuck_path(g.level))
	expect(say(g).begins_with("No free line is left") and g.plate.lost, "a dead end is named")
	g._restart()
	g.open_board(HOUSE)
	g._restart()
	var even: int = range(g.level["points"].size()).filter(func(v: int) -> bool: return not v in Rules.odd_dots(g.level))[0]
	g.reach(even)
	expect(say(g) == "" and not g.plate.lost, "a wrong start is the player's to find")
	g.set_warn(true)
	expect(say(g).begins_with("From here some lines stay dark") and g.plate.lost, "unless the switch asks to be told")
	g.set_warn(false)
	g._restart()


func _moving(g: Node) -> void:
	for index in [629, 0, 350]:
		g.open_board(index)
		expect(int(g.state["level"]) == index, "board %d opens although nothing before it is done" % index)
	var way: Array = g.level["path"]
	Qa.draw(g, way.slice(0, 5))
	g.open_board(351)
	expect(g.mark_of(350) == "begun" and g.mark_of(351) == "here_open", "the bulbs show what was begun")
	g.open_board(350)
	expect(g.state["path"] == way.slice(0, 5), "its path is still there")
	g._restart()
	g.open_board(351)
	g.open_board(350)
	g._undo()
	expect(g.state["path"] == way.slice(0, 5), "Undo still takes back Start again after a look at another board")
	var steps: int = g.history.size()
	g.open_board(350)
	expect(g.history.size() == steps, "choosing the present board keeps Undo")
	await close_game(g)
	var again := await open_game()
	expect(int(again.state["level"]) == 350 and again.state["path"] == way.slice(0, 5), "after a restart everything is as it was")
	expect(not again.undo_button.disabled, "and Undo still works")
	again._undo()
	expect(again.state["path"] == way.slice(0, 4), "line by line")
	again.set_warn(true)
	await close_game(again)
	again = await open_game()
	expect(again.warn, "the switch is remembered")
	again._restart()
	await close_game(again)
	again = await open_game()
	expect(again.state["path"].is_empty() and not again.undo_button.disabled, "after Start again and a restart of the app")
	again._undo()
	expect(again.state["path"] == way.slice(0, 4), "Undo still brings the path back")
	for i in range(330, 430):
		if i != 350:
			Milestones.record(str(i), Boards.COUNT)
	solve_by_taps(again)
	expect(again.next_button.text == "Books", "a finished book leads to the books")
	again._next()
	expect(again.sheets.page == "books", "and opens them")
	await close_game(again)
