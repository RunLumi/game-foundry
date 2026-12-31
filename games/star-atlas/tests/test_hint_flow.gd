extends "res://tests/base.gd"
## The Hint key on the real scene: first the place and the reason, then the step; Undo; mistakes.


func run() -> void:
	var g := await open_game()
	for number in [1, 60, 150, 250, 350, 450]:
		g.open_board(number - 1)
		await settle(2)
		var before: Array = g.state["entries"].duplicate()
		g.hint_button.pressed.emit()
		expect(g.state["entries"] == before, "board %d: the first press changes nothing" % number)
		expect(not g.plate.hint_cells.is_empty() and g.plate.hint_area.size() >= g.plate.hint_cells.size(), "it rings the squares and lights the area")
		expect(say(g) != "" and say(g) == g.why_text(), "it says why")
		g.hint_button.pressed.emit()
		var changed := range(before.size()).filter(func(i: int) -> bool: return before[i] != g.state["entries"][i])
		expect(changed == g.plate.hint_cells, "the second press changes exactly the ringed squares")
		expect(HintLog.used(str(number - 1)) == 1, "and counts one hint")
		g._undo()
		expect(g.state["entries"] == before and g.plate.hint_cells.is_empty(), "one Undo takes it all back")
		g._hint()
		g._tap(0)
		expect(g.plate.hint_cells.is_empty() and g.plate.hint_area.is_empty(), "a tap puts the hint away")
		g._restart()
		var presses := 0
		while not g.is_solved() and presses < 300:
			g.hint_button.pressed.emit()
			presses += 1
		expect(g.is_solved(), "board %d: Hint alone finishes it (%d presses)" % [number, presses])
		expect(say(g).contains("hints"), "the page says how many hints it took (%s)" % say(g))
	# A wrong queen: named, then taken away; not counted.
	g.open_board(120)
	var wrong := range(g.cells.size()).filter(func(i: int) -> bool: return not i in g.solution)[0] as int
	g._set_entry(wrong, 1)
	g._hint()
	expect(int(g.state["entries"][wrong]) == 1 and g.plate.hint_cells == [wrong], "a wrong queen is shown")
	g._hint()
	expect(int(g.state["entries"][wrong]) == 0 and HintLog.used("120") == 0, "and taken away by the second press, uncounted")
	await close_game(g)
