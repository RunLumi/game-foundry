extends "res://tests/base.gd"
## A thousand random strokes, taps and hints on the real scene: Undo brings back every state in turn,
## and what is saved is always what is shown.


func run() -> void:
	var g := await open_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for index in [Boards.START, 260, 420, 650, 20]:
		g.open_board(index)
		g._restart()
		g.history.clear()
		var seen: Array = [g.state["lines"]]
		var all: int = g.level["w"] * g.level["h"]
		for n in 200:
			if g.is_solved():
				break
			var steps: int = g.history.size()
			if rng.randf() < 0.1:
				g._hint()
			elif rng.randf() < 0.05:
				g._restart()
			else:
				var at := rng.randi_range(0, all - 1)
				g.press(at)
				for k in rng.randi_range(0, 9):
					at = g.level["near"][at][rng.randi_range(0, g.level["near"][at].size() - 1)]
					g.drag(at)
				g.lift()
			if g.history.size() > steps:
				seen.append(g.state["lines"])
			expect(g.state["lines"] == seen[-1] and Rules.checked(g.level, g.state["lines"]) == seen[-1], "board %d: every change is a step" % index)
		expect(Progress.load_saved()["lines"] == g.state["lines"], "board %d: what is shown is saved" % index)
		while seen.size() > 1:
			expect(g.state["lines"] == seen.pop_back(), "board %d: Undo goes back step by step" % index)
			g._undo()
		expect(g.state["lines"] == seen[0] and g.undo_button.disabled, "board %d: back at the start" % index)
	await close_game(g)
