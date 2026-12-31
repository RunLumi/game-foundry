extends "res://tests/base.gd"
## Undo returns the exact state (QA checklist G4) on the real scene: random bridges, buoys, hints and
## restarts on random boards of all books, each undone through the Undo button, with the full game
## state compared after every undo.
const MOVES := 1000
const MOVES_PER_BOARD := 40


func _snapshot(g: Node) -> String:
	return JSON.stringify({"state": g.state, "history": g.history.size()})


func run() -> void:
	clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	var g := await open_game()
	var moves := 0
	var changed := 0
	var mismatches := 0
	while moves < MOVES:
		g.open_board(rng.randi_range(0, Boards.COUNT - 1))
		g._restart()
		for k in rng.randi_range(0, g.solution.size() - 2):
			g._join(k)
		for step in MOVES_PER_BOARD:
			var before := _snapshot(g)
			var kind := rng.randi_range(0, 9)
			var edge := rng.randi_range(0, g.level["edges"].size() - 1)
			if kind == 0 and not g.is_solved():
				g._hint()
				g._hint()
			elif kind == 1 and g.state["entries"] != Rules.blank(g.level):
				g._restart()
			elif kind == 2:
				g._buoy(edge)
			else:
				if Rules.in_the_way(g.level, g.state["entries"], edge) < 0 and not g.is_solved():
					g._join(edge)
			if _snapshot(g) != before:
				changed += 1
				g.undo_button.pressed.emit()
				if _snapshot(g) != before:
					mismatches += 1
			moves += 1
			if moves % 20 == 0:
				await process_frame
	expect(moves == MOVES and changed > MOVES * 0.9, "most of the %d moves changed the board (%d)" % [moves, changed])
	expect(mismatches == 0, "Undo restored the exact state every time (%d misses)" % mismatches)
	await close_game(g)
