extends "res://tests/base.gd"
## Motion on the real scene: with Reduce motion nothing moves; without it a cage that makes its clue
## burns, and is at rest within a second. The switch is remembered.
const Motion = preload("res://scripts/motion.gd")


func run() -> void:
	var g := await open_game()
	g.set_reduced_motion(true)
	expect(g.motion.reduced_motion and g.kiln.still, "the switch reaches the page and the board")
	press(g, 0, int(g.solution[0]))
	press(g, 4, int(g.solution[4]))
	var cage: int = g.kiln.cage_at(0)
	expect(g.kiln.is_fired(cage) and not g.kiln.moving() and g.kiln._heat[cage] == 1.0, "reduced: the cage is glazed at once")
	solve_by_keys(g)
	expect(not g.kiln.moving() and g.kiln._shine == 1.0, "reduced: no light runs over the finished board")
	g._next()
	expect(Motion.running(g.kiln) == 0, "reduced: the next board does not slide")
	g.set_reduced_motion(false)
	g._restart()
	var cells: Array = g.level["cages"][0]["cells"]
	for cell in cells:
		press(g, cell, int(g.solution[cell]))
	await settle(2)
	cage = g.kiln.cage_at(cells[0])
	expect(g.kiln.moving() and g.kiln._heat[cage] < 1.0, "with motion the cage burns")
	await create_timer(0.8).timeout
	expect(not g.kiln.moving() and g.kiln._heat[cage] == 1.0, "and is glazed soon")
	# two cages one after the other: neither stays half burned
	for index in [1, 2]:
		for cell in g.level["cages"][index]["cells"]:
			press(g, cell, int(g.solution[cell]))
	await create_timer(0.8).timeout
	expect(g.kiln._heat[1] == 1.0 and g.kiln._heat[2] == 1.0, "quick work leaves no cage half burned")
	# a number taken out while its cage burns: the cage is clay again and stays so
	var last: int = g.level["cages"][2]["cells"][0]
	press(g, last, 0)
	press(g, last, int(g.solution[last]))
	await settle(3)
	expect(g.kiln.moving(), "the cage burns once more")
	g._undo()
	await create_timer(0.8).timeout
	expect(not g.kiln.is_fired(2) and g.kiln._heat[2] == 0.0, "undone in the middle, it is clay")
	g.set_reduced_motion(true)
	await close_game(g)
	g = await open_game()
	expect(g.motion.reduced_motion, "the switch is remembered")
	await close_game(g)
