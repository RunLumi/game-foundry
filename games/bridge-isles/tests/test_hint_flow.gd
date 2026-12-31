extends "res://tests/base.gd"
## The Hint key on the real scene: first the place and the reason, then the step; Undo; mistakes.


func run() -> void:
	clean()
	var g := await open_game()
	for number in [1, 60, 150, 250, 350, 450]:
		g.open_board(number - 1)
		await settle(2)
		var before: Array = g.state["entries"].duplicate()
		g.hint_button.pressed.emit()
		expect(g.state["entries"] == before, "board %d: the first press changes nothing" % number)
		expect(not g.sea.hint_cells.is_empty() and not g.sea.hint_area.is_empty(), "board %d: it rings the pairs and lights the islands" % number)
		expect(say(g) != "" and say(g) == g.why_text(), "board %d: it says why" % number)
		g.hint_button.pressed.emit()
		var changed := []
		for e in before.size():
			if before[e] != g.state["entries"][e]:
				changed.append(e)
		var ringed: Array = g.sea.hint_cells.duplicate()
		ringed.sort()
		expect(changed.size() > 0 and changed == ringed or (changed.size() > 0 and ringed.is_empty()), "board %d: the second press changes exactly the ringed pairs" % number)
		expect(HintLog.used(str(number - 1)) == 1, "board %d: and counts one hint" % number)
		g._undo()
		expect(g.state["entries"] == before and g.sea.hint_cells.is_empty(), "board %d: one Undo takes it all back" % number)
		g._hint()
		var free := free_edge(g.level, g.state["entries"])
		g._join(free)
		expect(g.sea.hint_cells.is_empty() and g.sea.hint_area.is_empty(), "board %d: a drawn bridge puts the hint away" % number)
		g._restart()
		var presses := 0
		while not g.is_solved() and presses < 400:
			g.hint_button.pressed.emit()
			presses += 1
		expect(g.is_solved(), "board %d: Hint alone finishes it (%d presses)" % [number, presses])
		expect(say(g).contains("hint"), "board %d: the page says how many hints it took (%s)" % [number, say(g)])
	# A wrong bridge: named, then taken away; not counted.
	g.open_board(120)
	var wrong := -1
	var value := 0
	for e in g.solution.size():
		if int(g.solution[e]) == 0 and wrong < 0:
			wrong = e
			value = 1
	if wrong < 0:
		for e in g.solution.size():
			if int(g.solution[e]) == 1 and wrong < 0:
				wrong = e
				value = 2
	g._set_entry(wrong, value)
	g._hint()
	expect(int(g.state["entries"][wrong]) == value and g.sea.hint_cells == [wrong], "a wrong bridge is shown")
	g._hint()
	expect(int(g.state["entries"][wrong]) == int(g.solution[wrong]) and HintLog.used("120") == 0, "and put right by the second press, uncounted")
	await close_game(g)
