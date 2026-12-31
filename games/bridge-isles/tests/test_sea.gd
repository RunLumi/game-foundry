extends "res://tests/base.gd"
## The water and the islands, with pointer events pushed into g.sea._gui_input: drawing from an
## island, taps, holds, strokes that wander off, crossings, solved boards, animation that comes to
## rest, and every island hit on every board size.

const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const DIRECTIONS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


func _mouse(sea: Node, at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	sea._gui_input(ev)


func _move(sea: Node, at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	sea._gui_input(ev)


## Draws from island `a` toward the neighbor in direction `way` (a screen step, y down).
func _draw_from(g: Node, a: int, way: Vector2i) -> void:
	var start: Vector2 = g.sea.point(a)
	var step: Vector2 = Vector2(way) * float(g.sea._side) * 0.6
	_mouse(g.sea, start, true)
	_move(g.sea, start + step)
	_mouse(g.sea, start + step, false)
	await settle(1)


func _way_to(g: Node, a: int, b: int) -> Vector2i:
	var d: Vector2 = g.sea.point(b) - g.sea.point(a)
	return Vector2i(signi(int(roundf(d.x))), signi(int(roundf(d.y))))


func _tap(g: Node, at: Vector2) -> void:
	_mouse(g.sea, at, true)
	_mouse(g.sea, at, false)


func run() -> void:
	clean()
	var g := await open_game()
	await _drawing(g)
	await _taps(g)
	await _crossing(g)
	await _solved(g)
	await _rest(g)
	await close_game(g)
	await _hit_targets()


func _drawing(g: Node) -> void:
	await g.open_board(0)
	await settle(3)
	var level: Dictionary = g.level
	var pick := -1
	for e in level["edges"].size():
		var clues: Array = [level["clues"][level["edges"][e][0]], level["clues"][level["edges"][e][1]]]
		if mini(int(clues[0]), int(clues[1])) >= 2 and Rules.in_the_way(level, g.state["entries"], e) < 0:
			pick = e
			break
	expect(pick >= 0, "board 1 has a pair between two islands that need two bridges")
	var a := int(level["edges"][pick][0])
	var b := int(level["edges"][pick][1])
	await _draw_from(g, a, _way_to(g, a, b))
	expect(int(g.state["entries"][pick]) == 1, "drawing from an island toward its neighbor builds")
	await _draw_from(g, a, _way_to(g, a, b))
	expect(int(g.state["entries"][pick]) == 2, "again gives two")
	await _draw_from(g, a, _way_to(g, a, b))
	expect(int(g.state["entries"][pick]) == 0, "again takes both away")

	var before: Array = g.state["entries"].duplicate()
	var empty_way := Vector2i.ZERO
	for way in DIRECTIONS:
		if not g.sea._ways[a].has(way):
			empty_way = way
			break
	await _draw_from(g, a, empty_way)
	expect(g.state["entries"] == before, "drawing where there is no neighbor does nothing")
	g.sea.selected = -1

	var mid_pair := -1
	for e in level["edges"].size():
		var pa: Array = level["nodes"][level["edges"][e][0]]
		var pb: Array = level["nodes"][level["edges"][e][1]]
		if absi(pa[0] - pb[0]) + absi(pa[1] - pb[1]) >= 2 and Rules.in_the_way(level, g.state["entries"], e) < 0 and int(g.state["entries"][e]) == 0 and e != pick:
			mid_pair = e
			break
	if mid_pair >= 0:
		var mid: Vector2 = (g.sea.point(level["edges"][mid_pair][0]) + g.sea.point(level["edges"][mid_pair][1])) * 0.5
		expect(g.sea.island_at(mid) == -1, "the water between two islands is not an island")
		_tap(g, mid)
		await settle(1)
		expect(int(g.state["entries"][mid_pair]) == 1, "a tap on the water between two islands builds")

		var held := -1
		for e in level["edges"].size():
			if int(g.state["entries"][e]) == 0 and e != mid_pair and Rules.in_the_way(level, g.state["entries"], e) < 0 and e != pick:
				var pa2: Array = level["nodes"][level["edges"][e][0]]
				var pb2: Array = level["nodes"][level["edges"][e][1]]
				if absi(pa2[0] - pb2[0]) + absi(pa2[1] - pb2[1]) >= 2:
					held = e
					break
		if held >= 0:
			var at: Vector2 = (g.sea.point(level["edges"][held][0]) + g.sea.point(level["edges"][held][1])) * 0.5
			_mouse(g.sea, at, true)
			g.sea._process(0.5)
			_mouse(g.sea, at, false)
			await settle(1)
			expect(int(g.state["entries"][held]) == Rules.CLOSED, "a held finger sets a buoy")
			expect(Rules.BUILT[int(g.state["entries"][held])] == 0, "and does not also build on release")

	var wander := Vector2.INF
	for y in range(0, 12):
		for x in range(0, 12):
			var p: Vector2 = g.sea._origin + Vector2(x, y) * g.sea._side * 0.4 + Vector2(0.2, 0.2) * g.sea._side
			if g.sea.edge_at(p) < 0 and g.sea.island_at(p) < 0 and wander == Vector2.INF:
				wander = p
	if wander != Vector2.INF:
		var entries_before: Array = g.state["entries"].duplicate()
		_mouse(g.sea, wander, true)
		_move(g.sea, wander + Vector2(g.sea._side * 0.9, 0))
		_mouse(g.sea, wander + Vector2(g.sea._side * 0.9, 0), false)
		await settle(1)
		expect(g.state["entries"] == entries_before, "a finger that wanders over open water does nothing")
	g.open_board(0)
	solve_by_drawing(g)
	await settle(1)
	g.sea.selected = -1


func _taps(g: Node) -> void:
	g.open_board(1)
	await settle(3)
	var level: Dictionary = g.level
	var free := free_edge(level, g.state["entries"])
	var a := int(level["edges"][free][0])
	var b := int(level["edges"][free][1])
	_tap(g, g.sea.point(a))
	await settle(1)
	expect(g.sea.selected == a, "tapping an island chooses it")
	_tap(g, g.sea.point(b))
	await settle(1)
	expect(int(g.state["entries"][free]) == 1 and g.sea.selected == -1, "tap A then B builds")
	_tap(g, g.sea.point(a))
	_tap(g, g.sea.point(a))
	expect(g.sea.selected == -1, "tapping A twice deselects it")
	g.sea.selected = -1


## Another bridge in the way is refused with its sentence; nothing changes.
func _crossing(g: Node) -> void:
	var idx := -1
	var f := -1
	for index in range(Boards.FIRST[1], Boards.COUNT):
		var crossed := Rules.crossings(Boards.make(index))
		for pair in crossed.size():
			if not crossed[pair].is_empty() and idx < 0:
				idx = index
				f = pair
	g.open_board(idx)
	await settle(3)
	var e: int = Rules.crossings(g.level)[f][0]
	g._set_entry(f, 1)
	var before: Array = g.state["entries"].duplicate()
	var a := int(g.level["edges"][e][0])
	await _draw_from(g, a, _way_to(g, a, int(g.level["edges"][e][1])))
	expect(say(g) == "Another bridge is in the way." and g.state["entries"] == before, "a crossing bridge is refused with its sentence and nothing changes")
	g.sea.selected = -1


func _solved(g: Node) -> void:
	g.open_board(0)
	solve_by_drawing(g)
	await settle(2)
	var before: Array = g.state["entries"].duplicate()
	var a := 0
	await _draw_from(g, a, _way_to(g, a, int(g.level["edges"][0][1])))
	_tap(g, g.sea.point(a))
	expect(g.state["entries"] == before, "a solved board ignores taps and drawing")
	g.sea.selected = -1


## Animations come to rest: processing stops; with Reduce motion nothing animates at all.
func _rest(g: Node) -> void:
	g.open_board(2)
	await settle(3)
	var e := free_edge(g.level, g.state["entries"])
	g._join(e)
	var start := Time.get_ticks_msec()
	while g.sea.is_processing() and Time.get_ticks_msec() - start < 4000:
		await process_frame
	expect(not g.sea.is_processing(), "after the animations end the page stops processing")
	g.sea.still = true
	g._join(free_edge(g.level, g.state["entries"]))
	await settle(1)
	expect(not g.sea.is_processing(), "with Reduce motion nothing animates")
	g.sea.still = false


func _hit_targets() -> void:
	clean()
	var g := await open_game(SIZES[0])
	for index in [0, 180, 280, 380, 480]:
		for size in SIZES:
			root.size = size
			g.open_board(index)
			await settle(4)
			var ok := true
			var reach := Rect2(Vector2.ZERO, g.sea.size)
			for i in g.level["nodes"].size():
				if g.sea.island_at(g.sea.point(i)) != i or not reach.has_point(g.sea.point(i)):
					ok = false
				if g.sea.isles[i].size.x < 44.0 or g.sea.isles[i].size.y < 44.0:
					ok = false
			expect(ok, "board %d at %dx%d: every island is hit by its own point and its button is 44 pt or more" % [index + 1, size.x, size.y])
	await close_game(g)
