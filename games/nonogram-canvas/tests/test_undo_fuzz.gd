extends "res://tests/base.gd"
## A thousand random strokes, notes and hints on the real scene: Undo brings back every state in turn, and
## what is saved is always what is shown.


func run() -> void:
	var g := await open_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for index in [0, 140, 250, 320, 100]:
		g.open_board(index)
		g._restart()
		g.history.clear()
		var seen: Array = [g.state["marks"]]
		var all: int = g.board["n"] * g.board["n"]
		for turn in 200:
			if g.is_solved():
				break
			var steps: int = g.history.size()
			if rng.randf() < 0.1:
				g._hint()
			elif rng.randf() < 0.05:
				g._restart()
			elif rng.randf() < 0.1:
				g.set_tool(rng.randi_range(1, 2))
			else:
				g.press(rng.randi_range(0, all - 1))
				for k in rng.randi_range(0, 9):
					g.drag(rng.randi_range(0, all - 1))
				g.lift()
			if g.history.size() > steps:
				seen.append(g.state["marks"])
			expect(g.state["marks"] == seen[-1] and g.easel.state == seen[-1], "board %d: every change is a step" % index)
		expect(Progress.load_saved()["marks"] == g.state["marks"], "board %d: what is shown is saved" % index)
		while seen.size() > 1:
			expect(g.state["marks"] == seen.pop_back(), "board %d: Undo goes back step by step" % index)
			g._undo()
		expect(g.state["marks"] == seen[0] and g.undo_button.disabled, "board %d: back at the start" % index)
	await close_game(g)
