extends SceneTree
## Mind the Piano rules (scripts/rules.gd): the sixty rooms, cells, reach and path, slide and its
## refusals, reversibility on seeded random walks, replay and the order of least moves.
## Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	test_count_and_chapters()
	test_rooms_valid_at_start()
	test_cells_of_kinds()
	test_cells_of_edges()
	test_piece_at()
	test_reach_and_path_agree()
	test_corner_in_one_move()
	test_corner_sofa_gap()
	test_slide_refusals()
	test_reversible_random_walks()
	test_replay()
	test_least_moves_rise()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


## A room written by hand, in the same shape as R.room(i).
func make_room(w: int, h: int, pillars: Array, side: int, goal: int, kinds: Array, start: Array) -> Dictionary:
	return {"i": -1, "ch": 0, "w": w, "h": h, "pillars": pillars, "side": side, "goal": goal, "min": 0,
		"states": 0, "kinds": PackedInt32Array(kinds), "start": PackedInt32Array(start)}


## Random legal moves from start until the piano reaches the door, the position has no move, or
## limit moves were made. Returns {"history": [[piece, was, to], ...], "end": position}.
func random_walk(r: Dictionary, rng: RandomNumberGenerator, limit: int) -> Dictionary:
	var pos: PackedInt32Array = r["start"]
	var history: Array = []
	while history.size() < limit and not R.solved(r, pos):
		var options: Array = []
		for p in pos.size():
			for t in R.reach(r, pos, p):
				options.append([p, t])
		if options.is_empty():
			break
		var pick: Array = options[rng.randi_range(0, options.size() - 1)]
		history.append([pick[0], pos[pick[0]], pick[1]])
		pos = R.slide(r, pos, pick[0], pick[1])
	return {"history": history, "end": pos}


func test_count_and_chapters() -> void:
	expect(R.count() == 60, "there are 60 rooms, got %d" % R.count())
	var per := [0, 0, 0, 0, 0, 0]
	for i in R.count():
		per[R.chapter_of(i)] += 1
	for c in 6:
		expect(per[c] == 10, "chapter %d has ten rooms, got %d" % [c, per[c]])
	expect(R.chapter_of(9) == 0 and R.chapter_of(10) == 1 and R.chapter_of(59) == 5, "chapter_of splits at ten")


func test_rooms_valid_at_start() -> void:
	for i in R.count():
		var r: Dictionary = R.room(i)
		var pos: PackedInt32Array = r["start"]
		var w: int = r["w"]
		var h: int = r["h"]
		var g: PackedInt32Array = R.grid(r, pos)
		var total := 0
		var fits := true
		for p in pos.size():
			var cells: Array[int] = R.cells_of(r, r["kinds"][p], pos[p])
			fits = fits and not cells.is_empty()
			total += cells.size()
		expect(fits, "room %d: every piece lies inside the room at the start" % i)
		var covered := 0
		var pillar_cells := 0
		for c in g:
			if c >= 0:
				covered += 1
			if c == R.PILLAR:
				pillar_cells += 1
		expect(covered == total, "room %d: no two pieces overlap at the start" % i)
		expect(pillar_cells == r["pillars"].size(), "room %d: no piece covers a pillar at the start" % i)
		expect(not R.solved(r, pos), "room %d: not solved at the start" % i)
		expect(pos[R.PIANO] != int(r["goal"]), "room %d: the piano is not at the door at the start" % i)
		var goal_cells: Array[int] = R.cells_of(r, 0, int(r["goal"]))
		expect(not goal_cells.is_empty(), "room %d: the piano fits at the goal" % i)
		var clear := true
		for c in goal_cells:
			clear = clear and not r["pillars"].has(c)
		expect(clear, "room %d: no pillar covers the goal" % i)
		var min_x := 99
		var max_x := -1
		var min_y := 99
		var max_y := -1
		for c in goal_cells:
			min_x = mini(min_x, c % w)
			max_x = maxi(max_x, c % w)
			min_y = mini(min_y, c / w)
			max_y = maxi(max_y, c / w)
		var flush: bool = [max_y == h - 1, max_x == w - 1, min_x == 0, min_y == 0][int(r["side"])]
		expect(flush, "room %d: the goal lies against the wall named by side %d" % [i, int(r["side"])])


func test_cells_of_kinds() -> void:
	var room := make_room(5, 5, [], 0, 0, [0], [0])
	var sizes := [4, 1, 2, 2, 3, 3, 3, 3, 3, 3]
	for k in 10:
		var cells: Array[int] = R.cells_of(room, k, 6)
		expect(cells.size() == sizes[k], "kind %d covers %d squares" % [k, sizes[k]])
		expect(cells.size() == R.CELLS[k].size(), "kind %d matches CELLS" % k)
	expect(R.cells_of(room, 0, 6) == [6, 7, 11, 12], "piano at 6 covers 6, 7, 11, 12")
	expect(R.cells_of(room, 1, 6) == [6], "single at 6 covers 6")
	expect(R.cells_of(room, 2, 6) == [6, 7], "wide 2x1 at 6 covers 6, 7")
	expect(R.cells_of(room, 3, 6) == [6, 11], "tall 1x2 at 6 covers 6, 11")
	expect(R.cells_of(room, 4, 6) == [6, 7, 8], "long 3x1 at 6 covers 6, 7, 8")
	expect(R.cells_of(room, 5, 6) == [6, 11, 16], "long 1x3 at 6 covers 6, 11, 16")
	expect(R.cells_of(room, 6, 6) == [6, 11, 12], "corner sofa 6 misses its top right square")
	expect(R.cells_of(room, 7, 6) == [6, 7, 11], "corner sofa 7 misses its bottom right square")
	expect(R.cells_of(room, 8, 6) == [6, 7, 12], "corner sofa 8 misses its bottom left square")
	expect(R.cells_of(room, 9, 6) == [7, 11, 12], "corner sofa 9 misses its top left square")


func test_cells_of_edges() -> void:
	for dims in [[5, 5], [4, 6]]:
		var w: int = dims[0]
		var h: int = dims[1]
		var room := make_room(w, h, [], 0, 0, [0], [0])
		for k in 10:
			for a in w * h:
				var inside := true
				for o in R.CELLS[k]:
					var v: Vector2i = o
					if a % w + v.x >= w or a / w + v.y >= h:
						inside = false
				var cells: Array[int] = R.cells_of(room, k, a)
				expect(inside == (not cells.is_empty()), "%dx%d kind %d at %d: [] exactly when it leaves" % [w, h, k, a])
				if inside:
					expect(cells.size() == R.CELLS[k].size(), "%dx%d kind %d at %d covers all its squares" % [w, h, k, a])
		expect(R.cells_of(room, 0, -1).is_empty(), "%dx%d: anchor -1 gives []" % [w, h])
		expect(R.cells_of(room, 0, w * h).is_empty(), "%dx%d: anchor past the room gives []" % [w, h])


func test_piece_at() -> void:
	var room := make_room(4, 4, [15], 0, 0, [0, 1], [0, 10])
	var pos: PackedInt32Array = room["start"]
	expect(R.piece_at(room, pos, 0) == 0, "piece_at: the piano covers 0")
	expect(R.piece_at(room, pos, 1) == 0, "piece_at: the piano covers 1")
	expect(R.piece_at(room, pos, 4) == 0, "piece_at: the piano covers 4")
	expect(R.piece_at(room, pos, 2) == R.FLOOR, "piece_at: 2 is empty floor")
	expect(R.piece_at(room, pos, 10) == 1, "piece_at: the single covers 10")
	expect(R.piece_at(room, pos, 15) == R.PILLAR, "piece_at: 15 is a pillar")
	expect(R.piece_at(room, pos, 16) == R.PILLAR, "piece_at: past the room reads as a pillar")
	expect(R.piece_at(room, pos, -1) == R.PILLAR, "piece_at: before the room reads as a pillar")


func test_reach_and_path_agree() -> void:
	for i in R.count():
		var r: Dictionary = R.room(i)
		var w: int = r["w"]
		var pos: PackedInt32Array = r["start"]
		var g: PackedInt32Array = R.grid(r, pos)
		for p in pos.size():
			var targets: PackedInt32Array = R.reach(r, pos, p)
			var last_steps := 0
			for t in targets:
				expect(t != pos[p], "room %d piece %d: a move changes the anchor" % [i, p])
				var way: PackedInt32Array = R.path(r, pos, p, t)
				expect(not way.is_empty(), "room %d piece %d: reach %d has a path" % [i, p, t])
				if way.is_empty():
					continue
				expect(way[0] == pos[p], "room %d piece %d: path starts at the present anchor" % [i, p])
				expect(way[way.size() - 1] == t, "room %d piece %d: path ends at the target" % [i, p])
				expect(way.size() >= last_steps, "room %d piece %d: reach is nearest first" % [i, p])
				last_steps = way.size()
				for s in range(1, way.size()):
					var a: int = way[s - 1]
					var b: int = way[s]
					var step: int = absi(a % w - b % w) + absi(a / w - b / w)
					expect(step == 1, "room %d piece %d: each step is one square, none diagonal" % [i, p])
					var cells: Array[int] = R.cells_of(r, r["kinds"][p], b)
					var free := not cells.is_empty()
					for c in cells:
						free = free and (g[c] == R.FLOOR or g[c] == p)
					expect(free, "room %d piece %d: each square on the way is legal" % [i, p])
			for a in r["w"] * r["h"]:
				if a != pos[p] and not targets.has(a):
					expect(R.path(r, pos, p, a).is_empty(), "room %d piece %d: no path to unreachable %d" % [i, p, a])


func test_corner_in_one_move() -> void:
	# Cell 1 is a pillar, so the single at 0 must turn down and then right to reach 6.
	var room := make_room(4, 4, [1], 2, 8, [0, 1], [10, 0])
	var pos: PackedInt32Array = room["start"]
	expect(R.reach(room, pos, 1).has(6), "a single goes round a corner in one move")
	expect(R.path(room, pos, 1, 6) == PackedInt32Array([0, 4, 5, 6]), "the way round is down, then right")
	expect(R.slide(room, pos, 1, 6) == PackedInt32Array([10, 6]), "one slide round the corner")
	expect(R.replay(room, [[1, 6]]) == PackedInt32Array([10, 6]), "replay of the corner move")


func test_corner_sofa_gap() -> void:
	# The sofa at 0 covers 0, 4, 5; its empty top right square is cell 1.
	var room := make_room(4, 4, [], 2, 8, [0, 6, 1], [10, 0, 2])
	var pos: PackedInt32Array = room["start"]
	expect(R.piece_at(room, pos, 1) == R.FLOOR, "the sofa's empty square is floor")
	expect(R.reach(room, pos, 2).has(1), "another piece can use the sofa's empty square")
	expect(R.slide(room, pos, 2, 1) == PackedInt32Array([10, 0, 1]), "the single moves into the gap")


func test_slide_refusals() -> void:
	# The piano at 4 is one step from the door at 0 (top wall); the single at 15 is free.
	var room := make_room(4, 4, [], 3, 0, [0, 1], [4, 15])
	var pos: PackedInt32Array = room["start"]
	var room_before: Dictionary = room.duplicate(true)
	var pos_before: PackedInt32Array = pos.duplicate()

	var legal: PackedInt32Array = R.slide(room, pos, 0, 0)
	expect(legal == PackedInt32Array([0, 15]), "the piano moves one step to the door")
	expect(room == room_before, "slide does not change the room")
	expect(pos == pos_before, "slide does not change the position")

	expect(R.slide(room, pos, 0, 3) == pos, "an illegal move (off the room) returns the same position")
	expect(R.slide(room, pos, 1, 4) == pos, "a move onto the piano returns the same position")
	expect(R.slide(room, pos, 5, 0) == pos, "an unknown piece returns the same position")
	expect(R.slide(room, pos, -1, 0) == pos, "a negative piece returns the same position")
	expect(R.slide(room, pos, 1, 15) == pos, "a target equal to the present place returns the same position")
	expect(pos == pos_before and room == room_before, "refusals do not change the arguments")

	var solved: PackedInt32Array = R.slide(room, pos, 0, 0)
	expect(R.solved(room, solved), "the piano at the door is solved")
	expect(R.reach(room, solved, 1).has(14), "the single could move to 14 if the room were not solved")
	expect(R.slide(room, solved, 1, 14) == solved, "no move once solved returns the same position")


func test_reversible_random_walks() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261231
	var doors := 0
	for i in range(0, 60, 5):
		var r: Dictionary = R.room(i)
		var start: PackedInt32Array = r["start"]
		var total := 0
		while total < 300:
			var walk: Dictionary = random_walk(r, rng, 300 - total)
			var history: Array = walk["history"]
			expect(not history.is_empty(), "room %d: a random walk can move" % i)
			if history.is_empty():
				break
			var cur: PackedInt32Array = walk["end"]
			total += history.size()
			if R.solved(r, cur):
				doors += 1
			var forward: Array = []
			for h in history:
				forward.append([h[0], h[2]])
			expect(R.replay(r, forward) == cur, "room %d: replay of a walk gives its end" % i)
			for h in range(history.size() - 1, -1, -1):
				var piece: int = history[h][0]
				var was: int = history[h][1]
				var back: PackedInt32Array = cur.duplicate()
				back[piece] = was
				expect(R.reach(r, cur, piece).has(was), "room %d: move %d can be taken back" % [i, h])
				if not R.solved(r, cur):
					expect(R.slide(r, cur, piece, was) == back, "room %d: the taking back is a legal move" % i)
				cur = back
			expect(cur == start, "room %d: taking back every move gives the start" % i)
	print("walks that reached the door: %d" % doors)


func test_replay() -> void:
	# The piano at 4 steps up to the door at 0 (top wall); the single at 15 is free.
	var room := make_room(4, 4, [], 3, 0, [0, 1], [4, 15])
	var start: PackedInt32Array = room["start"]
	expect(R.replay(room, []) == start, "no moves give the start")
	expect(R.replay(room, [[0.0, 0.0]]) == PackedInt32Array([0, 15]), "float move numbers are accepted")
	expect(R.replay(room, [[0, 0]]) == PackedInt32Array([0, 15]), "integer move numbers are accepted")
	expect(R.replay(room, [[0, 0], [1, 14]]).is_empty(), "a move after the end is refused")
	expect(R.replay(room, [[1, 4]]).is_empty(), "a move onto the piano is refused")
	expect(R.replay(room, [[0, 3]]).is_empty(), "a move off the room is refused")
	expect(R.replay(room, [[-1, 0]]).is_empty(), "a negative piece is refused")
	expect(R.replay(room, [[0, -3]]).is_empty(), "a negative target is refused")
	expect(R.replay(room, [["a", 0]]).is_empty(), "a string is refused")
	expect(R.replay(room, [[0]]).is_empty(), "a move of one number is refused")
	expect(R.replay(room, [[0, 0, 0]]).is_empty(), "a move of three numbers is refused")
	expect(R.replay(room, ["move"]).is_empty(), "a move that is not an array is refused")
	expect(R.replay(room, [null]).is_empty(), "null is refused")


func test_least_moves_rise() -> void:
	for i in R.count() - 1:
		if R.chapter_of(i) == R.chapter_of(i + 1):
			expect(int(R.room(i + 1)["min"]) >= int(R.room(i)["min"]),
				"room %d needs at least as many moves as room %d" % [i + 1, i])
