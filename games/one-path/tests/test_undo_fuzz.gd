extends "res://tests/base.gd"
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps, hints and
## restarts on random boards of all books, each undone through the Undo button, with the full game
## state compared after every undo. A tap that changes nothing must leave nothing to undo.
const MOVES := 1000
const MOVES_PER_BOARD := 40


func _snapshot(g: Node) -> String:
	return JSON.stringify({"state": g.state, "history": g.history})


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
		Qa.draw(g, g.level["path"].slice(0, rng.randi_range(1, g.level["path"].size() - 1)))
		for step in MOVES_PER_BOARD:
			var before := _snapshot(g)
			var path: Array = g.state["path"].duplicate()
			var kind := rng.randi_range(0, 9)
			if kind == 0:
				g._hint()
				g._hint()
			elif kind == 1:
				g._restart()
			else:
				var ways := Rules.ways(g.level, Rules.left(g.level, path), path[-1]) if not path.is_empty() else []
				g.reach(ways[0][1] if kind > 5 and not ways.is_empty() else rng.randi_range(0, g.cells.size() - 1))
			moves += 1
			if _snapshot(g) == before:
				continue
			if g.state["path"] == path.slice(0, -1) and kind > 1:  # a tap on the dot before is an Undo itself
				g.reach(path[-1])
				mismatches += int(g.state["path"] != path)
				continue
			changed += 1
			g.undo_button.pressed.emit()
			mismatches += int(_snapshot(g) != before)
			if moves % 20 == 0:
				await process_frame
	print("  %d moves, %d of them changed the board" % [moves, changed])
	expect(changed > 400, "many moves changed the board (%d)" % changed)
	expect(mismatches == 0, "Undo restored the exact state every time (%d misses)" % mismatches)
	await close_game(g)
