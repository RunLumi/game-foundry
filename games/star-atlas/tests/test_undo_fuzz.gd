extends "res://tests/base.gd"
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps, hints and
## restarts on random boards of all books, each undone through the Undo button, with the full game
## state compared after every undo.
const MOVES := 1000
const MOVES_PER_BOARD := 40


func _snapshot(g: Node) -> String:
	return JSON.stringify({"state": g.state, "history": g.history.size()})


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var g := await open_game()
	var moves := 0
	var changed := 0
	var mismatches := 0
	while moves < MOVES:
		g.open_board(rng.randi_range(0, Boards.COUNT - 1))
		g._restart()
		for k in rng.randi_range(0, g.solution.size() - 2):
			g._set_entry(g.solution[k], 1)
		for step in MOVES_PER_BOARD:
			var before := _snapshot(g)
			var kind := rng.randi_range(0, 9)
			if kind == 0 and not g.is_solved():
				g._hint()
				g._hint()
			elif kind == 1 and g.state["entries"] != Rules.blank(g.level):
				g._restart()
			else:
				g._tap(rng.randi_range(0, g.cells.size() - 1))
			if _snapshot(g) != before:
				changed += 1
			g.undo_button.pressed.emit()
			if _snapshot(g) != before:
				mismatches += 1
			moves += 1
			if moves % 20 == 0:
				await process_frame
	expect(moves == MOVES and changed == MOVES, "every one of %d moves changed the board (%d)" % [moves, changed])
	expect(mismatches == 0, "Undo restored the exact state every time (%d misses)" % mismatches)
	await close_game(g)
