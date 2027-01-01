extends "res://tests/base.gd"
## Undo returns the exact state (QA checklist G4): random swaps, knots, hints and restarts
## on random boards of all books, each taken back through the Undo key.
const MOVES := 1000


func _snapshot(g: Node) -> String:
	return JSON.stringify([g.state, g.history.size()])


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var g := await open_game()
	var changed := 0
	var misses := 0
	for move in MOVES:
		if move % 40 == 0:
			g.open_board(rng.randi_range(0, Boards.COUNT - 1))
			g._restart()
		var n := int(g.level["size"])
		if not g.is_solved():
			tap(g, rng.randi_range(0, n * n - 1))
		var before := _snapshot(g)
		var kind := rng.randi_range(0, 11)
		if kind == 0:
			for i in 14:
				g._hint()
				if _snapshot(g) != before:
					break
		elif kind == 1:
			g._restart()
		elif kind < 5:
			g._tie()
		else:
			var row := rng.randi_range(0, n - 1) * n
			g.swap(row + rng.randi_range(0, n - 1), row + rng.randi_range(0, n - 1))
		if _snapshot(g) != before:
			changed += 1
			g.undo_button.pressed.emit()
			if _snapshot(g) != before:
				misses += 1
			if rng.randf() < 0.7:  # go on from somewhere else
				var pair := loose_pair(g, rng.randi_range(0, n - 2))
				if not pair.is_empty():
					g.swap(pair[0], pair[1])
		if move % 25 == 0:
			await process_frame
	expect(changed > MOVES * 0.5, "most moves changed the board (%d)" % changed)
	expect(misses == 0, "Undo restored the exact state every time (%d misses)" % misses)
	await close_game(g)
