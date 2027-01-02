extends "res://tests/base.gd"
## Every hint is true and is enough: hints alone finish every board, and each sentence is checked against
## the board by a method that shares no code with the hints.


func run() -> void:
	var said := {}
	for index in ALL:
		if index % 3 != 0 and index < 286 and index >= 130 or index >= Boards.COUNT and index % 9 != 0 or index < 130 and index % 5 != 0:
			continue
		var board := Boards.make(index)
		var state := Rules.blank(board)
		for step in 400:
			if Rules.complete(board, state):
				break
			var hint := Hints.next_hint(board, state)
			expect(hint["kind"] == "reveal" and not hint["cells"].is_empty(), "board %d, step %d: there is a hint" % [index, step])
			if hint["kind"] != "reveal":
				break
			_check(board, Rules.understood(board, state), hint, index)
			var word := (hint["text"] as String).get_slice(": ", 1).replace(str(_number(hint)), "N")
			said[word] = int(said.get(word, 0)) + 1
			state = state.duplicate()
			for c in hint["cells"]:
				expect(state[c] == 0, "board %d: a hint is about open squares" % index)
				state[c] = hint["value"]
		expect(Rules.complete(board, state), "board %d: hints alone finish it" % index)
	print("  ", said)
	expect(said.size() == 4, "all four reasons are used (%d)" % said.size())
	_mistakes()


func _number(hint: Dictionary) -> int:
	var found := RegEx.create_from_string("the (\\d+) goes").search(hint["text"])
	return int(found.get_string(1)) if found != null else -1


## All fillings of the line by counting through them (up to 2^15), not by placing numbers.
func _check(board: Dictionary, state: Array, hint: Dictionary, index: int) -> void:
	var n: int = board["n"]
	var k: int = hint["line"]
	var down: bool = hint["down"]
	var line := Rules.line(state, k, down, n)
	var numbers: Array = board["cols" if down else "rows"][k]
	expect((hint["text"] as String).begins_with(("Column %d: " if down else "Row %d: ") % (k + 1)), "board %d: the sentence names the line (%s)" % [index, hint["text"]])
	var places: Array = hint["cells"].map(func(c: int) -> int: return c / n if down else c % n)
	expect(hint["cells"].all(func(c: int) -> bool: return (c % n if down else c / n) == k), "board %d: the squares lie in it" % index)
	var open := range(n).filter(func(p: int) -> bool: return line[p] == 0)
	var fits := []
	for bits in 1 << open.size():
		var full := line.duplicate()
		for i in open.size():
			full[open[i]] = Rules.PAINT if bits >> i & 1 else Rules.MARK
		if Rules.runs(full) == numbers:
			fits.append(full)
	expect(not fits.is_empty() and fits.all(func(f: Array) -> bool: return places.all(func(p: int) -> bool: return f[p] == hint["value"])),
		"board %d: %s: holds for all %d ways" % [index, hint["text"], fits.size()])
	if hint["text"].contains("only one way"):
		expect(fits.size() == 1, "board %d: there is only one way (%d)" % [index, fits.size()])
	if hint["text"].contains("goes, it covers"):
		var size := _number(hint)
		var which := range(numbers.size()).filter(func(i: int) -> bool: return numbers[i] == size)
		expect(which.any(func(i: int) -> bool: return fits.all(func(f: Array) -> bool: return places.all(func(p: int) -> bool: return _stretch_at(f, p) == i))),
			"board %d: %s: always the same number covers them" % [index, hint["text"]])
	expect(hint["value"] == (Rules.MARK if hint["text"].contains("no number") else Rules.PAINT), "board %d: the sentence says what to do" % index)


## Which stretch of the line covers a place.
func _stretch_at(line: Array, place: int) -> int:
	var at := -1
	for p in place + 1:
		if line[p] == Rules.PAINT and (p == 0 or line[p - 1] != Rules.PAINT):
			at += 1
	return at


func _mistakes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for index in [3, 140, 200, 240, 300, 500]:
		var board := Boards.make(index)
		for turn in 20:
			var state := Rules.blank(board)
			var wrong := []
			for c in state.size():
				if rng.randf() < 0.4:
					state[c] = rng.randi_range(1, 2)
					if (state[c] == Rules.PAINT) != (board["answer"][c] == 1):
						wrong.append(c)
			var hint := Hints.next_hint(board, state)
			expect(wrong.is_empty() or hint["kind"] == "mistake" and hint["cells"] == wrong and hint["value"] == 0, "board %d: exactly the wrong squares are ringed" % index)
	expect(Hints.next_hint(Boards.make(0), Boards.make(0)["answer"])["kind"] == "none", "a finished board needs no hint")
