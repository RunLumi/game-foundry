extends "res://tests/base.gd"
## Hints from positions that are part-built correctly: each hint is a reveal until the board is
## finished; a wrong bridge or a wrong buoy is named as a mistake and the hint repairs it.


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	var finished := 0
	for k in 600:
		var index := rng.randi_range(0, Boards.COUNT - 1)
		var level := Boards.make(index)
		var sol: Array = Boards.solution(index)
		var share := rng.randf()
		var entries := Rules.blank(level)
		for e in sol.size():
			if rng.randf() < share:
				entries[e] = int(sol[e])
				if int(sol[e]) == 0 and rng.randf() < 0.1:
					entries[e] = Rules.CLOSED
		var guard := 0
		var stuck := false
		while not Rules.complete(level, entries) and guard < 400:
			guard += 1
			var hint := Hints.next_hint(level, entries, sol)
			if hint["kind"] != "reveal":
				stuck = true
				break
			entries = hint["entries"]
		expect(not stuck, "board %d: from a correct part-built position the hints reveal until it is solved" % index)
		expect(Rules.built(entries) == Rules.built(sol), "board %d: the hints finish the stored solution" % index)
		finished += 1
	expect(finished == 600, "600 part-built positions were played out")

	for k in 200:
		var index := rng.randi_range(0, Boards.COUNT - 1)
		var level := Boards.make(index)
		var sol: Array = Boards.solution(index)
		var zeros := []
		var ones := []
		for e in sol.size():
			if sol[e] == 0:
				zeros.append(e)
			elif sol[e] == 1:
				ones.append(e)
		if zeros.is_empty() and ones.is_empty():
			continue
		var entries := Rules.blank(level)
		var wrong := -1
		if not zeros.is_empty():
			wrong = zeros[rng.randi_range(0, zeros.size() - 1)]
			entries[wrong] = 1
			_repaired(level, sol, entries, wrong)
		if not ones.is_empty():
			wrong = ones[rng.randi_range(0, ones.size() - 1)]
			entries = Rules.blank(level)
			entries[wrong] = Rules.CLOSED
			_repaired(level, sol, entries, wrong)
	print("partial hints checked")


func _repaired(level: Dictionary, sol: Array, entries: Array, wrong: int) -> void:
	var hint := Hints.next_hint(level, entries, sol)
	expect(hint["kind"] == "mistake" and hint["cells"] == [wrong], "a wrong mark on pair %d is named as a mistake" % wrong)
	var fixed: Array = hint["entries"]
	expect(Rules.limits(fixed)[wrong] >= int(sol[wrong]) and Rules.built(fixed)[wrong] <= int(sol[wrong]), "the hint's entries are right for pair %d" % wrong)
	var next := Hints.next_hint(level, fixed, sol)
	expect(next["kind"] != "mistake", "after the repair no mistake is left on pair %d" % wrong)
