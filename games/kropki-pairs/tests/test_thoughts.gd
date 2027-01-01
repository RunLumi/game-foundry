extends "res://tests/base.gd"
## The line of thought behind a hint, checked by somebody who knows only the tied beads, the pearls
## and what the earlier thoughts said: every thought must follow, and the last one must leave no
## doubt. Boards in all states from untouched to nearly done. test_thoughts_b.gd takes other boards.
var seed_value := 11
const POSITIONS := 300
## Without the reason "group" these boards cannot be finished.
const GROUP_BOARDS := [198, 314, 330, 347, 348, 439, 444]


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
		var known: Array = range(answer.size()).map(func(c: int) -> int: return answer[c] if level["tied"].has(c) or rng.randf() < share else 0)
		if k % 2:  # half of the positions as they come up in play, up to the hardest one
			known = _on_the_way(level, answer, share)
		if not known.has(0):
			continue
		var start := Time.get_ticks_usec()
		var steps := Logic.explain(level, known)
		slowest = maxi(slowest, Time.get_ticks_usec() - start)
		var tag := "board %d, %d beads known" % [index, known.size() - known.count(0)]
		expect(not steps.is_empty(), "%s: there is a next thought" % tag)
		if steps.is_empty():
			continue
		longest = maxi(longest, steps.size())
		for step in steps:
			kinds[step["kind"]] = int(kinds.get(step["kind"], 0)) + 1
		_follow(level, known, answer, steps, tag)
		_check_words(level, known, answer, steps, tag)
	for index in GROUP_BOARDS:  # played from the first bead to the last
		var level := Boards.make(index)
		var answer := Boards.solution(index)
		var known := Logic.known_of(level, answer, answer.map(func(_v: int) -> int: return 0))
		while known.has(0):
			var steps := Logic.explain(level, known)
			expect(not steps.is_empty(), "board %d goes on" % index)
			if steps.is_empty():
				break
			for step in steps:
				kinds[step["kind"]] = int(kinds.get(step["kind"], 0)) + 1
			_follow(level, known, answer, steps, "board %d" % index)
			_check_words(level, known, answer, steps, "board %d" % index)
			known[steps[-1]["cell"]] = steps[-1]["value"]
	print("  thoughts by kind %s, longest line %d, slowest %.1f ms" % [kinds, longest, slowest / 1000.0])
	for kind in Logic.KINDS:
		expect(kinds.has(kind), "the kind %s came up" % kind)


## A board played by the reasons: at a random time, or where the longest line of thought is needed.
func _on_the_way(level: Dictionary, answer: Array, share: float) -> Array:
	var none := answer.map(func(_v: int) -> int: return 0)
	var known := Logic.known_of(level, answer, none)
	var hardest := known.duplicate()
	var most := 0
	while known.count(0) > 1:
		var steps := Logic.explain(level, known)
		if steps.is_empty() or share > 0.5 and known.count(0) < known.size() * (1.5 - share):
			break
		if steps.size() > most:
			most = steps.size()
			hardest = known.duplicate()
		known[steps[-1]["cell"]] = answer[steps[-1]["cell"]]
	return known if share > 0.5 else hardest


## What the tied beads of rows and columns leave open, before any thought.
func _open(level: Dictionary, known: Array) -> Array:
	var n := int(level["size"])
	return range(known.size()).map(func(cell: int) -> Dictionary:
		var left := {}
		for d in range(1, n + 1):
			if known[cell] == d or known[cell] == 0 and not range(known.size()).any(func(o: int) -> bool: return Rules.same_line(o, cell, n) and known[o] == d):
				left[d] = true
		return left)


func _dot(level: Dictionary, a: int, b: int) -> String:
	for edge in level["edges"]:
		if edge[0] == mini(a, b) and edge[1] == maxi(a, b):
			return edge[2]
	return "?"


func _follow(level: Dictionary, known: Array, answer: Array, steps: Array, tag: String) -> void:
	var n := int(level["size"])
	var left := _open(level, known)
	for step in steps.slice(0, -1):
		for cut in step["cuts"]:
			var cell: int = cut[0]
			for d in Logic.digits(cut[1]):
				expect(int(answer[cell]) != d, "%s: a thought never crosses out the answer" % tag)
				match step["kind"]:
					"pair":
						var other: int = step["area"][1]
						expect(step["dot"] == _dot(level, cell, other), "%s: the thought names the right pearl" % tag)
						expect(not left[other].keys().any(func(o: int) -> bool: return Rules.fits(step["dot"], d, o)), "%s: nothing beside %d fits %d" % [tag, cell, d])
					"trio":
						var three: Array = step["area"]
						expect(three.size() == 3 and three.has(cell) and three[2] - three[1] == three[1] - three[0], "%s: three places in one line" % tag)
						var fits := false
						for a in left[three[0]]:
							for b in left[three[1]]:
								for c in left[three[2]]:
									fits = fits or [a, b, c][three.find(cell)] == d and a != c and Rules.fits(_dot(level, three[0], three[1]), a, b) and Rules.fits(_dot(level, three[1], three[2]), b, c)
						expect(not fits, "%s: no way to fill the three has %d at %d" % [tag, d, cell])
					"group":
						var held := {}
						var line: Array = Rules.lines(n)[step["line"]]
						for one in step["area"]:
							expect(line.has(one) and known[one] == 0, "%s: the group hangs in the line" % tag)
							held.merge(left[one])
						var numbers := held.keys()
						numbers.sort()
						expect(numbers.size() == step["area"].size() and numbers == Logic.digits(step["mask"]), "%s: as many numbers as places" % tag)
						expect(line.has(cell) and not step["area"].has(cell) and numbers.has(d), "%s: the others of the line lose them" % tag)
		for cut in step["cuts"]:
			for d in Logic.digits(cut[1]):
				left[cut[0]].erase(d)
	var last: Dictionary = steps[-1]
	var cell: int = last["cell"]
	expect(int(last["value"]) == int(answer[cell]) and known[cell] == 0, "%s: the bead is right and new" % tag)
	if last["kind"] == "single":
		expect(left[cell].keys() == [last["value"]], "%s: one number is left, %s" % [tag, left[cell].keys()])
	else:
		for other in Rules.lines(n)[last["line"]]:
			expect(other == cell or not left[other].has(last["value"]), "%s: no other place of the line takes it" % tag)


func _check_words(level: Dictionary, known: Array, answer: Array, steps: Array, tag: String) -> void:
	var knots: Array = known.map(func(v: int) -> int: return 1 if v > 0 else 0)
	var thoughts := Hints.thoughts(level, answer, knots, answer)
	expect(thoughts.size() <= Hints.MOST, "%s: never more than %d presses of talk" % [tag, Hints.MOST])
	if steps.size() > Hints.MOST:
		expect(thoughts[0]["text"].begins_with("A long line") and thoughts[0]["cells"] == [steps[-1]["cell"]], "%s: a cut line of thought says so" % tag)
		thoughts = thoughts.slice(1)
		steps = steps.slice(-thoughts.size())
	expect(thoughts.size() == steps.size() and thoughts[-1]["cell"] == steps[-1]["cell"], "%s: one sentence for each thought" % tag)
	for i in thoughts.size():
		var text: String = thoughts[i]["text"]
		expect(text != "" and not text.contains("%"), "%s: a whole sentence: %s" % [tag, text])
		for pair in [["The white pearl", "w"], ["The black pearl", "b"], ["No pearl", "."]]:
			expect(text.begins_with(pair[0]) == (steps[i].get("dot", "") == pair[1]), "%s: the sentence names the pearl of the thought" % tag)
		if text.begins_with("The tied beads around it"):
			expect(steps.size() == 1 and _open(level, known)[thoughts[i]["cell"]].size() == 1, "%s: row and column alone say so" % tag)
