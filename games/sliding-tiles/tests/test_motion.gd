extends "res://tests/base.gd"
## Motion on the real scene: with Reduce motion nothing slides and a finished board is whole at once; without
## it tiles travel and settle, taking back while they travel leaves nothing half done, and a finished board gets
## its light, which passes.


func run() -> void:
	var g := await open_game()
	g.set_reduced_motion(true)
	expect(g.motion.reduced_motion and g.board.still, "the switch reaches the page and the board")
	g.open_board(0)
	await settle(4)
	var pair := gap_and_neighbor(g)
	tap(g, pair[1])
	expect(g.board._shift.is_empty() and (g.board._slide == null or not g.board._slide.is_running()), "reduced: a tile moves at once, nothing slides")
	solve_by_route(g)
	expect(g.is_solved() and g.board._fill == 1.0 and g.board._sweep == 1.0, "reduced: the finished board is whole at once")
	g.set_reduced_motion(false)
	g.open_board(100)
	await settle(4)
	pair = gap_and_neighbor(g)
	tap(g, pair[1])
	expect(g.board._slide != null and g.board._slide.is_running(), "with motion a tile travels")
	g.undo_button.pressed.emit()
	g.undo_button.pressed.emit()
	expect(g.part["moves"] == 0 and g.part["back"].is_empty(), "taken back while they travel: no step is left")
	await create_timer(0.6).timeout
	expect(g.board._shift.is_empty() and not g.board._slide.is_running(), "and all is still soon")
	solve_by_route(g)
	expect(g.board._fill < 1.0, "the finished board gets its light")
	await create_timer(1.6).timeout
	expect(g.board._fill == 1.0 and g.board._sweep == 1.0, "which passes")
	g.set_reduced_motion(false)
	await close_game(g)
