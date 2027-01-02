extends "res://tests/harness.gd"
## The search answers what a plain search of every order of taps answers, on hundreds of small
## trays; a way it gives empties the tray; it says "unknown" and not "no" when it stops early.

const Solver = preload("res://scripts/solver.gd")
const Levels = preload("res://scripts/levels.gd")


func run() -> void:
	label = "solver"
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var yes := 0
	var no := 0
	for i in 500:
		var tray: Array = []
		var kinds := rng.randi_range(2, 3)
		for x in rng.randi_range(1, 4):
			var column: Array = []
			for y in rng.randi_range(1, 4):
				column.append(rng.randi_range(0, kinds - 1))
			tray.append(column)
		var truth := _brute(tray, {})
		var found := Solver.search(tray, 100000)
		var want: int = Solver.YES if truth else Solver.NO
		expect(found["answer"] == want, "tray %d %s: %d, every order says %d" % [i, str(tray), found["answer"], want])
		if found["answer"] == Solver.YES:
			yes += 1
			expect(_plays_out(tray, found["way"]), "the way for tray %d empties it" % i)
		else:
			no += 1
	expect(yes > 50 and no > 50, "both answers were tried (%d yes, %d no)" % [yes, no])
	expect(Solver.search([])["answer"] == Solver.YES, "an empty tray is already emptied")
	expect(Solver.search([[0]])["answer"] == Solver.NO, "one piece cannot go")
	var big: Array = Levels.build(90)["board"]
	expect(Solver.search(big, 3)["answer"] == Solver.UNKNOWN, "stopping early is not a no")
	# Every numbered tray has a way, so "no" at the start would be wrong.
	for n in range(1, Levels.COUNT + 1, 7):
		var made := Levels.build(n)
		var found := Solver.search(made["board"], 4000, 400)
		expect(found["answer"] != Solver.NO, "tray %d is not called hopeless" % n)
		if found["answer"] == Solver.YES:
			expect(_plays_out(made["board"], found["way"]), "the way found for tray %d empties it" % n)
		await process_frame


func _plays_out(tray: Array, way: Array) -> bool:
	var at := Rules.copy(tray)
	for cell in way:
		var group := Rules.group_at(at, cell)
		if group.size() < 2:
			return false
		at = Rules.take(at, group)
	return at.is_empty()


## Every order of taps, with no shortcut but remembering.
func _brute(tray: Array, seen: Dictionary) -> bool:
	if tray.is_empty():
		return true
	var key := str(tray)
	if seen.has(key):
		return seen[key]
	var out := false
	for group in Rules.groups(tray):
		if _brute(Rules.take(tray, group), seen):
			out = true
			break
	seen[key] = out
	return out
