extends "res://tests/base.gd"
## The rules, the exact "can it still be finished", and the hints, without a screen.


func run() -> void:
	_steps()
	_exact()
	_hints()
	_true_sentences()


func _steps() -> void:
	var level := {"points": [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)],
		"edges": [[0, 1, 0, 0.0], [1, 2, 1, 0.0], [2, 3, 2, 0.0], [3, 0, 0, 0.0]],
		"near": [[[0, 1], [3, 3]], [[0, 0], [1, 2]], [[2, 3]], [[2, 2], [3, 0]]]}
	expect(Rules.total(level) == 5, "a double line counts twice")
	expect(Rules.barred(level, Rules.left(level, [0]), 0, 1) == "", "a free line can be taken")
	expect(Rules.barred(level, Rules.left(level, [0]), 0, 2) == "none", "no line, no step")
	expect(Rules.barred(level, Rules.left(level, [0]), 2, 1) == "against", "not against the arrow")
	expect(Rules.barred(level, Rules.left(level, [0, 1]), 1, 0) == "lit", "not along a line that is lit")
	expect(Rules.barred(level, Rules.left(level, [2, 3]), 3, 2) == "", "a double line may be taken back at once")
	expect(Rules.barred(level, Rules.left(level, [2, 3, 2]), 2, 3) == "lit", "but not three times")
	expect(not Rules.valid_path(level, [2, 1]) and not Rules.valid_path(level, [0, 1, 0]) and not Rules.valid_path(level, [9]), "wrong paths are refused")
	expect(not Rules.valid_path(level, null) and not Rules.valid_path(level, [0.5]) and not Rules.valid_path(level, ["a"]) and Rules.valid_path(level, [0.0, 1.0]), "and paths that are none")


## can_finish against trying everything out, on small boards and on random places of larger ones.
func _exact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var answers := {true: 0, false: 0}
	for round in 500:
		var level := Boards.make(rng.randi_range(0, ALL - 1))
		var path := [rng.randi_range(0, level["points"].size() - 1)]
		var goal := maxi(0, Rules.total(level) - rng.randi_range(0, 11))
		while path.size() <= goal:
			var ways := Rules.ways(level, Rules.left(level, path), path[-1])
			if ways.is_empty():
				break
			path.append(ways[rng.randi_range(0, ways.size() - 1)][1])
		if Rules.total(level) - path.size() + 1 > 13:
			continue
		var truth := _search(level, Rules.left(level, path), path[-1], Rules.total(level) - path.size() + 1)
		answers[truth] += 1
		expect(Rules.can_finish(level, path) == truth, "can_finish is right after %s" % str(path))
	print("  compared with a full search: %d can be finished, %d cannot" % [answers[true], answers[false]])
	expect(answers[true] >= 60 and answers[false] >= 60, "both answers came up often")


func _search(level: Dictionary, rest: PackedInt32Array, at: int, count: int) -> bool:
	if count == 0:
		return true
	for way in Rules.ways(level, rest, at):
		rest[way[0]] -= 1
		var good := _search(level, rest, way[1], count - 1)
		rest[way[0]] += 1
		if good:
			return true
	return false


## Hints alone finish every kind of board, from any start they allow, and lead back from any mistake.
func _hints() -> void:
	var texts := {}
	for index in range(0, ALL, 5):
		var level := Boards.make(index)
		var path: Array = []
		for guard in 200:
			var hint := Hints.next_hint(level, path)
			if hint["kind"] == "none":
				break
			expect(hint["kind"] == "reveal" and hint["text"] != "" and hint["reveal_text"] != "", "board %d: a hint has a reason" % index)
			texts[hint["text"]] = true
			path = path + hint["cells"]
		expect(Rules.complete(level, path), "board %d is finished by hints alone" % index)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for round in 400:
		var level := Boards.make(rng.randi_range(0, ALL - 1))
		var path := [rng.randi_range(0, level["points"].size() - 1)]
		for k in rng.randi_range(0, 25):
			var ways := Rules.ways(level, Rules.left(level, path), path[-1])
			if ways.is_empty():
				break
			path.append(ways[rng.randi_range(0, ways.size() - 1)][1])
		var hint := Hints.next_hint(level, path)
		texts[hint["text"]] = true
		if hint["kind"] == "mistake":
			expect(not Rules.can_finish(level, path), "only a lost path is sent back")
			var kept := path.slice(0, hint["keep"])
			expect(Rules.can_finish(level, kept) and not Rules.can_finish(level, path.slice(0, int(hint["keep"]) + 1)), "back to the last good place, no further")
			expect(kept.is_empty() or hint["cells"] == [kept[-1]], "the ring is on that place")
		elif hint["kind"] == "reveal":
			expect(Rules.can_finish(level, path + hint["cells"]), "a step never leads astray")
	expect(texts.size() >= 9, "all kinds of reasons were given (%d)" % texts.size())


## Each sentence is checked against the board it was said about.
func _true_sentences() -> void:
	var said := {}
	for index in range(0, ALL, 3):
		var level := Boards.make(index)
		for size in range(0, level["path"].size() - 1):
			var path: Array = level["path"].slice(0, size)
			var hint := Hints.next_hint(level, path)
			said[hint["text"]] = int(said.get(hint["text"], 0)) + 1
			var rest := Rules.left(level, path)
			var ways: Array = [] if path.is_empty() else Rules.ways(level, rest, path[-1])
			var ok := true
			match hint["text"]:
				Hints.START_ANY:
					ok = Rules.odd_dots(level).is_empty() and range(level["points"].size()).all(func(v: int) -> bool: return Rules.can_finish(level, [v]))
				Hints.START_ODD:
					ok = Rules.odd_dots(level).size() == 2 and hint["cells"][0] in Rules.odd_dots(level)
				Hints.START_THIS:
					ok = Rules.can_finish(level, hint["cells"])
				Hints.ONLY:
					ok = ways.size() == 1
				Hints.FREE:
					ok = ways.size() > 1 and ways.all(func(way: Array) -> bool: return Rules.can_finish(level, path + [way[1]]))
				Hints.CUT:
					ok = not hint["crossed"].is_empty()
					for way in ways:
						if way[0] in hint["crossed"]:
							var after := Rules.left(level, path + [way[1]])
							var seen := Rules.reached(level, after, way[1])
							ok = ok and range(after.size()).any(func(i: int) -> bool: return after[i] > 0 and not seen.has(level["edges"][i][0]))
				Hints.WAIT:
					ok = not hint["crossed"].is_empty()
					for way in ways:
						ok = ok and Rules.can_finish(level, path + [way[1]]) != (way[0] in hint["crossed"])
				_:
					ok = false
			expect(ok, "board %d after %d dots: \"%s\" is true" % [index, size, hint["text"]])
	print("  sentences said: ", said)
