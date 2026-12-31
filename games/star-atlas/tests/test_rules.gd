extends "res://tests/base.gd"
## The rules, the reasons and the hints, without a screen.


func run() -> void:
	_rules()
	_reasons()
	_hints()


func _entries(level: Dictionary, queens: Array, crosses: Array = []) -> Array:
	var out := Rules.blank(level)
	for i in queens:
		out[i] = Rules.QUEEN
	for i in crosses:
		out[i] = Rules.CROSS
	return out


func _rules() -> void:
	var level := Boards.make(0)
	var n := int(level["size"])
	var right := _entries(level, Boards.queens(0))
	expect(Rules.complete(level, right), "the stored solution completes board 1")
	for i in Boards.queens(0):
		var less := right.duplicate()
		less[i] = 0
		expect(not Rules.complete(level, less), "a missing queen does not")
	expect(Rules.clash_kind(level, 0, 1) == "row", "same row")
	expect(Rules.clash_kind(level, 0, n * 2) == "column", "same column")
	var kinds := {}
	for a in n * n:
		for b in range(a + 1, n * n):
			var kind := Rules.clash_kind(level, a, b)
			kinds[kind] = true
			expect(kind == Rules.clash_kind(level, b, a), "a clash does not depend on the order")
			var free: bool = a / n != b / n and a % n != b % n and level["regions"][a] != level["regions"][b] and not Rules.touching(a, b, n)
			expect((kind == "") == free, "squares %d and %d: '%s'" % [a, b, kind])
	expect(kinds.size() == 5, "all four clashes and none occur (%s)" % str(kinds.keys()))
	expect(Rules.clashes(level, _entries(level, [0, 1, 2])).size() == 3, "three queens in a row clash in pairs")
	var gone := Rules.ruled_out(level, _entries(level, [0]))
	expect(gone.has(1) and gone.has(n) and gone.has(n + 1) and gone.has(n - 1) and not gone.has(0), "a queen rules out row, column and corner, not itself")
	expect(not Rules.valid_entries(level, [1, 2]) and not Rules.valid_entries(level, null) and not Rules.valid_entries(level, right.map(func(v: int) -> float: return v + 0.5)), "wrong entries are refused")
	var broken := level.duplicate(true)
	broken["regions"][n * n - 1] = broken["regions"][0]
	expect(not Rules.valid_level(broken) or broken["regions"] == level["regions"], "a region in two pieces is refused")


## From any correct state, whatever the player crossed out, a step never contradicts the solution.
func _reasons() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var used := {}
	# "Three share three" is needed on few boards: every fourth state comes from one of them.
	var threes := range(400, 500).filter(func(i: int) -> bool: return Logic.solve(Boards.make(i))["hardest"] == 4)
	for round in 1500:
		var index: int = rng.randi_range(0, Boards.COUNT + Boards.DAY_COUNT - 1) if round % 4 else threes[round / 4 % threes.size()]
		var level := Boards.make(index)
		var queens := Boards.queens(index)
		var entries := Rules.blank(level)
		if round % 4 < 2:  # somewhere in the middle of a game played by reasons: here the hard ones come up
			for k in rng.randi_range(0, 40):
				var played := Logic.next_step(level, entries)
				if played.is_empty():
					break
				for i in played["cells"]:
					entries[i] = played["value"]
		for i in entries.size():
			if i in queens:
				entries[i] = Rules.QUEEN if entries[i] == Rules.QUEEN or (round % 4 >= 2 and rng.randf() < 0.3) else 0
			elif rng.randf() < (0.02 if round % 4 < 2 else 0.35):
				entries[i] = Rules.CROSS
		if Rules.stars(entries).size() == queens.size():
			continue
		var step := Logic.next_step(level, entries)
		expect(not step.is_empty(), "board %d: a correct state always has a next step" % index)
		if step.is_empty():
			continue
		used[step["rule"]] = true
		expect(not step["cells"].is_empty(), "a step changes something")
		for i in step["cells"]:
			expect(int(entries[i]) == 0 and (i in queens) == (step["value"] == Rules.QUEEN), "board %d: %s is true for square %d" % [index, step["rule"], i])
	expect(used.size() == Logic.NAMES.size(), "all five reasons came up (%s)" % str(used.keys()))


## Hints alone finish boards of every book; every reason has a sentence of its own.
func _hints() -> void:
	var texts := {}
	for index in range(0, Boards.COUNT, 9) + range(400, 500, 3):
		var level := Boards.make(index)
		var queens := Boards.queens(index)
		var entries := Rules.blank(level)
		var guard := 0
		while not Rules.complete(level, entries) and guard < 200:
			guard += 1
			var hint := Hints.next_hint(level, entries, queens)
			expect(hint["kind"] == "reveal" and hint["text"] != "" and hint["reveal_text"] != "", "board %d: the hint has a reason" % index)
			texts[hint["text"]] = true
			for i in hint["cells"]:
				expect(i in hint["area"], "the squares of the step are in the light")
				entries[i] = hint["value"]
		expect(Rules.complete(level, entries), "board %d is finished by hints alone" % index)
	expect(texts.size() >= 14, "many different reasons were given (%d)" % texts.size())
	var level := Boards.make(0)
	var queens := Boards.queens(0)
	var wrong := range(25).filter(func(i: int) -> bool: return not i in queens)[0] as int
	expect(Hints.next_hint(level, _entries(level, [wrong]), queens)["kind"] == "mistake", "a wrong queen is named first")
	expect(Hints.next_hint(level, _entries(level, [], [queens[0]]), queens)["kind"] == "mistake", "a cross on a queen's square is named first")
	expect(Hints.next_hint(level, _entries(level, queens), queens)["kind"] == "none", "a finished board has no hint")
