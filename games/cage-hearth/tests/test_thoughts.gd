extends "res://tests/base.gd"
## The line of thought behind a hint, checked by somebody who knows only the board and what the
## earlier thoughts said: every thought must follow, and the last one must leave no doubt. Boards in
## all states from empty to nearly full. test_thoughts_b.gd takes other boards.
var seed_value := 11
const POSITIONS := 300


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds := {}
	var longest := 0
	var slowest := 0
	for k in POSITIONS:
		var index := rng.randi_range(0, Boards.COUNT + Boards.DAY_COUNT - 1)
		var level := Boards.make(index)
		var answer := Boards.solution(index)
		var share := rng.randf()
		var entries := Rules.blank(level)
		for cell in answer.size():
			if rng.randf() < share:
				entries[cell] = answer[cell]
		if k % 2:  # half of the positions as they come up in play, up to the hardest one
			entries = _on_the_way(level, answer, share)
		if not entries.has(0):
			entries[rng.randi_range(0, entries.size() - 1)] = 0
		var start := Time.get_ticks_usec()
		var steps := Logic.explain(level, entries)
		slowest = maxi(slowest, Time.get_ticks_usec() - start)
		var tag := "board %d, %d numbers in" % [index, entries.size() - entries.count(0)]
		expect(not steps.is_empty(), "%s: there is a next thought" % tag)
		if steps.is_empty():
			continue
		longest = maxi(longest, steps.size())
		for step in steps:
			kinds[step["kind"]] = int(kinds.get(step["kind"], 0)) + 1
		_follow(level, entries, answer, steps, tag)
		_check_words(level, entries, answer, steps, tag)
	print("  thoughts by kind %s, longest line %d, slowest %.1f ms" % [kinds, longest, slowest / 1000.0])
	for kind in Logic.KINDS:
		expect(kinds.has(kind), "the kind %s came up" % kind)


## A board played by the reasons: at a random time, or where the longest line of thought is needed.
func _on_the_way(level: Dictionary, answer: Array, share: float) -> Array:
	var entries := Rules.blank(level)
	var hardest := entries.duplicate()
	var most := 0
	while entries.count(0) > 1:
		var steps := Logic.explain(level, entries)
		if steps.is_empty() or share > 0.5 and entries.count(0) < entries.size() * (1.5 - share):
			break
		if steps.size() > most:
			most = steps.size()
			hardest = entries.duplicate()
		entries[steps[-1]["cell"]] = answer[steps[-1]["cell"]]
	return entries if share > 0.5 else hardest


## What rows and columns leave open, before any thought.
func _open(level: Dictionary, entries: Array) -> Array:
	var n := int(level["size"])
	var out: Array = []
	for cell in entries.size():
		var left := {}
		for d in range(1, n + 1):
			if int(entries[cell]) > 0:
				if int(entries[cell]) == d:
					left[d] = true
			elif not range(entries.size()).any(func(o: int) -> bool: return Rules.same_line(o, cell, n) and int(entries[o]) == d):
				left[d] = true
		out.append(left)
	return out


## Every way to fill a cage with what is left, by counting through all of them.
func _ways(level: Dictionary, cage: Dictionary, left: Array) -> Array:
	var n := int(level["size"])
	var cells: Array = cage["cells"]
	var out: Array = []
	for code in int(pow(n, cells.size())):
		var way: Array = []
		var rest: int = code
		for i in cells.size():
			way.append(rest % n + 1)
			rest /= n
		var ok := Rules.meets(cage, way)
		for i in cells.size():
			ok = ok and left[int(cells[i])].has(way[i])
			for j in i:
				ok = ok and not (way[i] == way[j] and Rules.same_line(int(cells[i]), int(cells[j]), n))
		if ok:
			out.append(way)
	return out


func _follow(level: Dictionary, entries: Array, answer: Array, steps: Array, tag: String) -> void:
	var n := int(level["size"])
	var left := _open(level, entries)
	for step in steps.slice(0, -1):
		var line: Array = Rules.lines(n)[step["line"]] if int(step["line"]) >= 0 else []
		var cage: Dictionary = level["cages"][step["cage"]] if int(step["cage"]) >= 0 else {}
		match step["kind"]:
			"clue":
				for cut in step["cuts"]:
					var at: int = cage["cells"].find(cut[0])
					for d in Logic.digits(cut[1]):
						expect(not _ways(level, cage, left).any(func(w: Array) -> bool: return w[at] == d), "%s: the clue really leaves no %d" % [tag, d])
			"lock":
				for way in _ways(level, cage, left):
					expect(range(way.size()).any(func(i: int) -> bool: return way[i] == step["digit"] and line.has(int(cage["cells"][i]))), "%s: the cage needs its number in that line" % tag)
				for cut in step["cuts"]:
					expect(line.has(cut[0]) and not cage["cells"].has(cut[0]) and Logic.digits(cut[1]) == [step["digit"]], "%s: only that number goes, from that line" % tag)
			"group":
				var held := {}
				for cell in step["area"]:
					expect(line.has(cell) and int(entries[cell]) == 0, "%s: the group stands in the line" % tag)
					held.merge(left[cell])
				var numbers := held.keys()
				numbers.sort()
				expect(numbers.size() == step["area"].size() and numbers == Logic.digits(step["mask"]), "%s: as many numbers as squares" % tag)
				for cut in step["cuts"]:
					expect(line.has(cut[0]) and not step["area"].has(cut[0]), "%s: the others of the line lose them" % tag)
		for cut in step["cuts"]:
			for d in Logic.digits(cut[1]):
				expect(int(answer[cut[0]]) != d, "%s: a thought never crosses out the answer" % tag)
				left[cut[0]].erase(d)
	var last: Dictionary = steps[-1]
	var cell: int = last["cell"]
	expect(int(last["value"]) == int(answer[cell]) and int(entries[cell]) == 0, "%s: the number is right and new" % tag)
	match last["kind"]:
		"given":
			expect(level["cages"].any(func(c: Dictionary) -> bool: return c["cells"] == [cell] and int(c["target"]) == int(last["value"])), "%s: a cage of one square" % tag)
		"single":
			expect(left[cell].keys() == [last["value"]], "%s: one number is left, %s" % [tag, left[cell].keys()])
		"line":
			for other in Rules.lines(n)[last["line"]]:
				expect(other == cell or not left[other].has(last["value"]), "%s: no other square of the line takes it" % tag)


func _check_words(level: Dictionary, entries: Array, answer: Array, steps: Array, tag: String) -> void:
	var thoughts := Hints.thoughts(level, entries, answer)
	expect(thoughts.size() == steps.size() and thoughts[-1]["cell"] == steps[-1]["cell"], "%s: one sentence for each thought" % tag)
	var everywhere := _open(level, Rules.blank(level))
	for i in thoughts.size():
		var text: String = thoughts[i]["text"]
		expect(text != "" and not text.contains("%"), "%s: a whole sentence: %s" % [tag, text])
		if text.contains("can never be"):
			var step: Dictionary = steps[i]
			var cage: Dictionary = level["cages"][step["cage"]]
			for cut in step["cuts"]:
				for d in Logic.digits(cut[1]):
					expect(not _ways(level, cage, everywhere).any(func(w: Array) -> bool: return w[cage["cells"].find(cut[0])] == d), "%s: never means never: %s" % [tag, text])
		if text.contains("already have every other number"):
			expect(steps.size() == 1 and _open(level, entries)[thoughts[i]["cell"]].size() == 1, "%s: row and column alone say so" % tag)
