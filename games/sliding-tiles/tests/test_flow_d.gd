extends "res://tests/base.gd"
## Random play on the real scene, 600 presses of random cells and undos, each compared with a plain model
## of the board after every step; and the face key, which cycles and survives a restart.


func run() -> void:
	var g := await open_game()
	g.open_board(505)
	await settle(4)
	_random_against_model(g)
	await _face(g)


## A plain model: slides by row and column arithmetic, no Rules. Returns [entries, moved] or [] when refused.
func _model_push(n: int, model: Array, cell: int) -> Array:
	var gap: int = model.find(0)
	if cell == gap or cell < 0 or cell >= n * n:
		return []
	var r0 := gap / n
	var c0 := gap % n
	var r1 := cell / n
	var c1 := cell % n
	if r0 != r1 and c0 != c1:
		return []
	var dr := signi(r1 - r0)
	var dc := signi(c1 - c0)
	var out := model.duplicate()
	var r := r0
	var c := c0
	var moved := 0
	while r != r1 or c != c1:
		out[r * n + c] = model[(r + dr) * n + (c + dc)]
		r += dr
		c += dc
		moved += 1
	out[r1 * n + c1] = 0
	return [out, moved]


func _random_against_model(g: Node) -> void:
	var n: int = g.tray["n"]
	var goal: Array = g.tray["goal"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var model: Array = g.part["entries"].duplicate()
	var moves := 0
	var back: Array = []
	var bad := 0
	for step in 600:
		if not back.is_empty() and rng.randf() < 0.15:
			var undone: Array = _model_push(n, model, back[-1])
			model = undone[0]
			moves -= int(undone[1])
			back.pop_back()
			g.undo_button.pressed.emit()
		else:
			var cell := rng.randi_range(0, n * n - 1)
			var options := legal_cells(g)
			if not options.is_empty() and rng.randf() < 0.8:
				cell = options[rng.randi_range(0, options.size() - 1)]
			var slid: Array = _model_push(n, model, cell)
			if model != goal and not slid.is_empty():
				back.append(model.find(0))
				model = slid[0]
				moves += int(slid[1])
			tap(g, cell)
		if g.part["entries"] != model or int(g.part["moves"]) != moves or g.part["back"] != back:
			bad += 1
			if bad == 1:
				push_error("step %d differs: game %s moves %d, model %s moves %d" % [step, str(g.part["entries"]), int(g.part["moves"]), str(model), moves])
			break
	expect(bad == 0, "600 random presses and undos agree with the plain model after each step")
	expect(back.size() == g.part["back"].size() and back.size() >= 50, "the steps back agree at the end, and the walk kept going (%d)" % back.size())


func _face(g: Node) -> void:
	var first: String = g.state["face"]
	var seen: Array = []
	for i in 3:
		g.face_button.pressed.emit()
		seen.append(g.state["face"])
	expect(seen[2] == first and seen.has("numbers") and seen.has("picture") and seen.has("both"),
		"the face key cycles numbers, picture, both from %s (%s)" % [first, str(seen)])
	for i in 3:
		if g.state["face"] != "picture":
			g.face_button.pressed.emit()
	expect(g.state["face"] == "picture", "the face key reaches the picture")
	await close_game(g)
	g = await open_game()
	expect(g.state["face"] == "picture" and g.board.face == "picture", "the chosen face survives a restart")
	await close_game(g)
