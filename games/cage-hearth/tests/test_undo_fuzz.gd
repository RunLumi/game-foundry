extends "res://tests/base.gd"
## Undo returns the exact state (QA checklist G4): random numbers, notes, erasing, hints and restarts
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
		var chosen := rng.randi_range(0, n * n - 1)
		if not g.is_solved():
			g.kiln.squares[chosen].pressed.emit()
		var before := _snapshot(g)
		var kind := rng.randi_range(0, 11)
		if kind == 0:
			for i in 12:
				g._hint()
				if _snapshot(g) != before:
					break
		elif kind == 1:
			g._restart()
		elif kind == 2:
			g.enter(0)
		else:
			g.noting = kind > 7
			g.enter(rng.randi_range(1, n))
		if _snapshot(g) != before:
			changed += 1
			g.undo_button.pressed.emit()
			if _snapshot(g) != before:
				misses += 1
			if rng.randf() < 0.6 and not g.is_solved():  # go on from somewhere else
				g.noting = false
				g.enter(rng.randi_range(1, n))
		if move % 25 == 0:
			await process_frame
	expect(changed > MOVES * 0.7, "most moves changed the board (%d)" % changed)
	expect(misses == 0, "Undo restored the exact state every time (%d misses)" % misses)
	await close_game(g)
