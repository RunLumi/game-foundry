extends "res://tests/base.gd"
## Playing on the real scene with a finger: the first board, drawing, sliding back, cutting, both ends,
## taps, a quick finger, Undo, moving between boards, restarting the app.


func _spot(g: Node, cell: int) -> Vector2:
	return g.town.global_position + g.town.spot(cell)


## A finger drawn along squares; `jumps` leaves out the squares between corners.
func _draw(g: Node, way: Array, land: bool = true, lift: bool = true, off: Vector2 = Vector2.ZERO) -> void:
	if land:
		await finger(_spot(g, way[0]) + off, 1)
	for i in range(1, way.size()):
		await finger((_spot(g, way[i - 1]) + _spot(g, way[i])) * 0.5 + off, 2)
		await finger(_spot(g, way[i]) + off, 2)
	if lift:
		await finger(_spot(g, way[-1]) + off, 0)


func run() -> void:
	var g := await open_game()
	await _first_board(g)
	await _every_size(g)
	await _back_and_cut(g)
	await _taps(g)
	_kept(g)
	await _loose(g)
	await _moving(g)


func _first_board(g: Node) -> void:
	expect(int(g.state["level"]) == Boards.START and g.cells.size() == 25, "a new player is at the first board at once")
	expect(not g.sheets.is_open() and not g.next_button.visible and g.town.coach.size() > 1, "a pointer shows the first line")
	expect(say(g).begins_with("Put your finger"), "and one sentence says it")
	var ways: Array = g.level["answer"]
	await _draw(g, ways[0])
	expect(Rules.is_joined(g.state["lines"][0]) and say(g).begins_with("Now the others"), "one stroke joins a line (%s)" % str(g.state["lines"][0]))
	expect(g.town.coach.is_empty() and Progress.load_saved()["lines"] == g.state["lines"], "the pointer leaves, the line is saved")
	expect(g.history.size() == 1, "a stroke is one step")
	for k in range(1, ways.size()):
		await _draw(g, ways[k])
	expect(g.is_solved() and g.next_button.visible and not g.hint_button.visible and say(g).begins_with("Every tram runs."), "all lines: the board offers Next")
	expect(Progress.is_done(g.state, Boards.START) and Milestones.solved_count() == 1, "it counts once")
	await _draw(g, [ways[0][0], ways[0][1]])
	expect(g.is_solved(), "a finger does not break a finished town")
	var rounds: int = g._review.completions()
	g._undo()
	expect(not g.is_solved() and g.hint_button.visible, "Undo opens the last line")
	await _draw(g, ways[-1])
	expect(g.is_solved() and g._review.completions() == rounds, "closing it again is no second round")
	g._next()
	await settle(2)
	expect(int(g.state["level"]) == Boards.START + 1 and say(g) == "", "Next opens the next, without words")


## Strokes a fifth of a square off the middle do boards of every size on both phones.
func _every_size(g: Node) -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for index in [0, 109, 125, 209, 300, 359, 420, 509, 560, 659]:
			g.open_board(index)
			await settle(24)
			g._restart()
			for way in g.level["answer"]:
				await _draw(g, way, true, true, Vector2(0.2, -0.2) * g.town._side)
			expect(g.is_solved(), "%s: board %d is done by finger" % [size, index])


func _back_and_cut(g: Node) -> void:
	g.open_board(600)
	await settle(24)
	g._restart()
	var ways: Array = g.level["answer"]
	var long: Array = ways.reduce(func(a: Array, b: Array) -> Array: return a if a.size() >= b.size() else b)
	var k: int = ways.find(long)
	await _draw(g, long.slice(0, 6), true, false)
	await _draw(g, [long[5], long[4], long[3]], false, true)
	expect(g.state["lines"][k][0] == long.slice(0, 4), "sliding back shortens the track")
	# One jump along a straight part: no square under a quick finger is missed.
	g._restart()
	var run := _straight_part(g.level)
	await finger(_spot(g, run[0]), 1)
	await finger(_spot(g, run[-1]), 2)
	await finger(_spot(g, run[-1]), 0)
	expect(g.state["lines"][run_line][0] == run, "one quick jump takes all squares on the way (%s, %s)" % [str(run), str(g.state["lines"][run_line])])
	# Over another track and back: it is whole again.
	g._restart()
	var target: Array = ways[0]
	Qa.stroke(g, target)
	var other := _beside(g, target)
	var before: Array = g.state["lines"]
	g.press(other[0])
	for c in other.slice(1):
		g.drag(c)
	expect(not Rules.is_joined(g.state["lines"][0]), "a track drawn over is cut")
	for i in range(other.size() - 2, -1, -1):
		g.drag(other[i])
	g.lift()
	expect(g.state["lines"] == before, "sliding back mends it")
	var steps: int = g.history.size()
	Qa.stroke(g, other)
	g._undo()
	expect(g.state["lines"] == before and g.history.size() == steps, "and so does Undo, in one step")
	await finger(_spot(g, run[0]), 1)
	await finger(_spot(g, run[1]), 2)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(Progress.load_saved()["lines"] == g.state["lines"] and g._stroke.is_empty(), "a stroke is saved when the app is put away under the finger")
	await finger(_spot(g, run[1]), 0)
	await finger(_spot(g, run[0]), 1)
	await finger(g.town.global_position + Vector2(-60, 900), 2)
	await finger(g.town.global_position + Vector2(-60, 900), 0)
	expect(g.town._finger == Vector2.INF, "a finger that leaves the town does no harm")


var run_line := 0


func _straight_part(l: Dictionary) -> Array:
	for k in l["answer"].size():
		var way: Array = l["answer"][k]
		if way.size() > 3 and way[1] - way[0] == way[2] - way[1] and way[2] - way[1] == way[3] - way[2]:
			run_line = k
			return way.slice(0, 4)
	return []


## A way from another line's stop onto the track `target`.
func _beside(g: Node, target: Array) -> Array:
	for k in range(1, g.level["stops"].size()):
		for from in g.level["stops"][k]:
			for q in g.level["near"][from]:
				if q in target and not g.level["stop_at"].has(q):
					return [from, q]
				if g.level["stop_at"].has(q):
					continue
				for r in g.level["near"][q]:
					if r in target and not g.level["stop_at"].has(r):
						return [from, q, r]
	return []


func _taps(g: Node) -> void:
	g.open_board(Boards.START + 3)
	await settle(24)
	g._restart()
	for way in g.level["answer"]:
		await _tap(g, way[0])
		var corner := 0
		for i in range(1, way.size()):
			if i == way.size() - 1 or way[i + 1] - way[i] != way[i] - way[i - 1]:
				await _tap(g, way[i])
				corner += 1
		expect(Rules.is_joined(g.state["lines"][g.level["answer"].find(way)]), "taps at the corners join a line (%d)" % corner)
	expect(g.is_solved(), "a board can be done by taps alone")
	g._restart()
	var lines: Array = g.state["lines"]
	await _tap(g, g.level["stops"][0][0])
	expect(g.state["lines"] == lines and g.history.size() > 0, "a tap on a stop changes nothing")
	# The keyboard presses squares the same way.
	var way: Array = g.level["answer"][0]
	g.cells[way[0]].pressed.emit()
	g.cells[way[1]].pressed.emit()
	expect(g.state["lines"][0][0].size() == 2 or Rules.is_joined(g.state["lines"][0]), "keys do as taps do")


func _tap(g: Node, cell: int) -> void:
	await finger(_spot(g, cell), 1)
	await finger(_spot(g, cell), 0)


## What must not happen by accident.
func _kept(g: Node) -> void:
	g.open_board(Boards.START)
	g._restart()
	var ways: Array = g.level["answer"]
	Qa.stroke(g, ways[0])
	var joined: Array = g.state["lines"]
	var steps: int = g.history.size()
	for twin in g.level["stops"][0]:
		for q in g.level["near"][twin]:
			if g.level["stop_at"].has(q) and g.level["stop_at"][q] != 0:
				Qa.stroke(g, [twin, q])
				expect(g.state["lines"] == joined, "a push against another stop leaves a joined line alone")
			elif not g.level["stop_at"].has(q):
				Qa.stroke(g, [twin, q, twin])
				expect(g.state["lines"] == joined, "out and back leaves it as it was")
	expect(g.history.size() == steps, "and is no step")
	g._hint()
	g.press(g.level["stops"][1][0])
	g.lift()
	expect(g.town.hint_cells.is_empty(), "a tap clears a hint")
	var before: Array = g.state["lines"]
	g._hint()
	expect(g.state["lines"] == before and g.town.hint_cells.size() == 1, "the next press shows it again before it draws")
	expect(g.cells[g.town.hint_cells[0]].accessibility_name.contains("The hint means this square"), "a screen reader finds the ringed square")
	g.chosen = Vector2i(1, 0)
	g._restart()
	before = g.state["lines"]
	g.press(g.level["near"][g.level["stops"][1][0]][0])
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(g.state["lines"] == before, "putting the app away is not a tap")
	solve_by_strokes(g)
	g.open_board(Boards.START + 1)
	g.open_board(Boards.START)
	expect(Progress.is_empty(g.state) and g.undo_button.disabled, "a finished board opens empty again, without old steps")


func _loose(g: Node) -> void:
	g.open_board(368)
	g._restart()
	Qa._loose(g)
	expect(say(g).begins_with("All numbers are joined") and not g.town.bare.is_empty(), "joined but not full: the page says so and points at the squares")
	expect(not g.next_button.visible, "and it is not done")
	g._restart()
	expect(g.town.bare.is_empty(), "the signs go")


func _moving(g: Node) -> void:
	for index in [659, 0, 400]:
		g.open_board(index)
		expect(int(g.state["level"]) == index, "board %d opens although nothing before it is done" % index)
	Qa.stroke(g, g.level["answer"][0])
	var lines: Array = g.state["lines"]
	g.open_board(401)
	expect(g.mark_of(400) == "begun" and g.mark_of(401) == "here_open", "the books know what was begun")
	g.open_board(400)
	expect(g.state["lines"] == lines, "its tracks are still there")
	g._restart()
	g.open_board(401)
	g.open_board(400)
	g._undo()
	expect(g.state["lines"] == lines, "Undo takes back Start again after a look at another board")
	await close_game(g)
	var again := await open_game()
	expect(int(again.state["level"]) == 400 and again.state["lines"] == lines, "after a restart everything is as it was")
	for i in range(360, 510):
		if i != 400:
			Milestones.record(str(i), Boards.COUNT)
	solve_by_strokes(again)
	expect(again.next_button.text == "Books", "a finished book leads to the books")
	again._next()
	expect(again.sheets.page == "books", "and opens them")
	await close_game(again)
