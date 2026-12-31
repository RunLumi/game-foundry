extends "res://tests/base.gd"
## Contrast of everything drawn, light that never flashes, and motion that comes to rest.
const P = preload("res://scripts/palette.gd")


func run() -> void:
	for pair in [["MUTED", P.MUTED, P.PAGE, 4.5], ["CREAM", P.CREAM, P.PAGE, 7.0], ["CREAM on keys", P.CREAM, P.PAGE_ALT, 7.0],
			["INK on gold", P.INK, P.GOLD, 7.0], ["outline of keys", P.EDGE, P.PAGE, 3.0], ["dark glass on the wall", P.GLASS, P.WALL, 2.8],
			["shine of dark glass on the wall", P.SHINE, P.WALL, 4.5], ["cross", P.WARN, P.WALL, 4.5], ["dots", P.CREAM, P.WALL, 7.0]]:
		var r := Display.ratio(pair[1], pair[2])
		expect(r >= pair[3], "%s: %.1f, at least %.1f" % [pair[0], r, pair[3]])
	for i in P.LIGHTS.size():
		expect(Display.ratio(P.LIGHTS[i], P.GLASS) >= 2.5, "light %d differs from dark glass (%.1f)" % [i, Display.ratio(P.LIGHTS[i], P.GLASS)])
		expect(Display.ratio(P.LIGHTS[i], P.WALL) >= 6.0 and Display.ratio(P.INK, P.LIGHTS[i]) >= 6.0, "light %d on the wall, ink on light %d" % [i, i])
	await _rest()


func _rest() -> void:
	var g := await open_game()
	g.set_reduced_motion(true)
	solve_by_taps(g)
	expect(g.plate._on == 1.0 and g.plate._at_rest(), "with Reduce motion the sign is on at once")
	g.set_reduced_motion(false)
	g._undo()
	while not is_zero_approx(g.plate._on):
		await process_frame
	solve_by_taps(g)
	expect(g.is_solved() and g.plate._on < 1.0, "otherwise it comes on slowly, and the game does not wait for it")
	var start := Time.get_ticks_msec()
	var last: float = g.plate._on
	var falls := 0
	while not g.plate._at_rest() and Time.get_ticks_msec() - start < 5000:
		await process_frame
		falls += int(g.plate._on < last - 0.0001)
		last = g.plate._on
	expect(falls == 0, "the light only rises: no flicker")
	await settle(2)
	expect(g.plate._at_rest() and not g.plate.is_processing(), "everything comes to rest")
	# A path under way: the ring breathes for a while, then nothing is drawn; a sheet stops it at once.
	g._undo()
	while not is_zero_approx(g.plate._on):
		await process_frame
	await settle(2)
	expect(g.plate.is_processing(), "the ring breathes")
	var drawn := [0]
	g.plate.draw.connect(func() -> void: drawn[0] += 1)
	await settle(20)
	expect(drawn[0] == 0, "and the wall is not drawn again for it (%d)" % drawn[0])
	g.sheets.open_menu()
	await settle(2)
	expect(not g.plate.is_processing(), "under a sheet the wall rests")
	g.sheets.close_all()
	await settle(2)
	expect(g.plate.is_processing(), "and wakes when the sheet is gone")
	g.plate._quiet = 7.9
	await create_timer(0.4).timeout
	expect(not g.plate.is_processing(), "after eight quiet seconds it rests by itself")
	await close_game(g)
