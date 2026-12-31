extends "res://tests/base.gd"
## Contrast of everything drawn, the washes for color-blind players, and motion that comes to rest.
const P = preload("res://scripts/palette.gd")
const Tints = preload("res://scripts/tints.gd")
const Constellation = preload("res://scripts/constellation.gd")


func run() -> void:
	for pair in [["MUTED", P.MUTED, P.PAGE, 4.5], ["CREAM", P.CREAM, P.PAGE, 7.0], ["CREAM on keys", P.CREAM, P.PAGE_ALT, 7.0],
			["INK on gold", P.INK, P.GOLD, 7.0], ["gold on night", P.GOLD, P.NIGHT, 4.5], ["outline of keys", P.EDGE, P.PAGE, 3.0]]:
		var r := Display.ratio(pair[1], pair[2])
		expect(r >= pair[3], "%s: %.1f, at least %.1f" % [pair[0], r, pair[3]])
	for i in P.WASHES.size():
		expect(Display.ratio(P.INK, P.WASHES[i]) >= 7.0, "ink on wash %d (%.1f)" % [i, Display.ratio(P.INK, P.WASHES[i])])
	expect(Display.ratio(P.WARN_DEEP, P.CREAM) >= 4.5, "the clash line on its light edge")
	var worst := INF
	for index in Boards.COUNT + Boards.DAY_COUNT:
		var level := Boards.make(index)
		var washes := Tints.washes(level)
		var seen := {}
		for w in washes:
			seen[w] = true
		expect(washes.size() == int(level["size"]) and seen.size() == washes.size(), "board %d: every region has a wash of its own" % index)
		for pair in Tints.borders(level):
			worst = minf(worst, Tints.distance(P.WASHES[washes[pair.x]], P.WASHES[washes[pair.y]]))
	print("  nearest neighboring washes, also without green: %.3f (Oklab)" % worst)
	expect(worst >= 0.045, "neighbors differ clearly on every board (%.3f)" % worst)
	expect(Tints.washes(Boards.make(5)) == Tints.washes(Boards.make(5)), "a board keeps its colors")
	_lines()
	await _rest()


## The constellation visits every star once, starts at the first and never crosses itself.
func _lines() -> void:
	for index in Boards.COUNT:
		var n := int(Boards.make(index)["size"])
		var queens := Boards.queens(index)
		var chain := Constellation.chain(queens, n)
		var sorted := chain.duplicate()
		sorted.sort()
		expect(sorted == queens and chain[0] == queens[0], "board %d: one line through all stars" % index)
		var at := chain.map(func(i: int) -> Vector2: return Vector2(i % n, i / n))
		for a in at.size() - 1:
			for b in range(a + 2, at.size() - 1):
				expect(Geometry2D.segment_intersects_segment(at[a], at[a + 1], at[b], at[b + 1]) == null, "board %d: the line does not cross itself" % index)


func _rest() -> void:
	var g := await open_game()
	g.set_reduced_motion(true)
	solve_by_taps(g)
	expect(g.plate._night == 1.0 and g.plate._at_rest(), "with Reduce motion the night is there at once")
	g.set_reduced_motion(false)
	g._undo()
	while not g.plate._at_rest():
		await process_frame
	expect(g.plate._night == 0.0, "after Undo the day comes back")
	solve_by_taps(g)
	expect(g.is_solved() and g.plate._night < 1.0, "otherwise it falls, and the game does not wait for it")
	var start := Time.get_ticks_msec()
	while not g.plate._at_rest() and Time.get_ticks_msec() - start < 4000:
		await process_frame
	expect(g.plate._at_rest() and not g.plate.is_processing(), "everything comes to rest")
	await close_game(g)
	g = await open_game()
	expect(not g.motion.reduced_motion, "the switch is remembered")
	await close_game(g)
