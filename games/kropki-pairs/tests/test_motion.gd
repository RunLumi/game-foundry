extends "res://tests/base.gd"
## Motion on the real scene: with Reduce motion nothing moves; without it beads travel, then clear,
## and quick work leaves nothing half done.
const Motion = preload("res://scripts/motion.gd")


func _settled(g: Node) -> bool:
	return not g.board.moving() and g.board._shift.is_empty() and range(g.board._light.size()).all(func(c: int) -> bool:
		return g.board._light[c] == (1.0 if g.board.is_lit(c) else 0.0))


func run() -> void:
	var g := await open_game()
	g.set_reduced_motion(true)
	expect(g.motion.reduced_motion and g.board.still, "the switch reaches the page and the board")
	solve_by_taps(g)
	expect(g.is_solved() and _settled(g) and g.board._shine == 1.0, "reduced: beads are in place and clear at once, no light runs")
	g._next()
	expect(Motion.running(g.board) == 0, "reduced: the next board does not slide")
	g.set_reduced_motion(false)
	g.open_board(100)
	var pair := loose_pair(g)
	g.swap(pair[0], pair[1])
	expect(g.board.moving() and g.board._shift.size() == 2, "with motion two beads travel")
	g.swap(pair[0], pair[1])
	g._undo()
	g._undo()
	expect(g.state["moves"] == 0 and g.state["entries"] == Rules.blank(g.level), "taken back while they travel")
	await create_timer(1.0).timeout
	expect(_settled(g), "and all is still soon")
	solve_by_taps(g)
	expect(g.board._shine < 1.0, "the finished board gets its light")
	await create_timer(2.2).timeout
	expect(_settled(g) and g.board._shine == 1.0, "which passes")
	await close_game(g)
