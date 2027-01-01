extends "res://tests/base.gd"
## Every sentence of a hint is true of the board it is said about, from random right positions too: a
## single way on is single, a square "empty for good" and a line "shut in" are found again by a full
## search on small boards, and a mistake is taken back to where it began.


func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var said := {}
	for index in range(Boards.START, ALL, 11) + range(0, 110, 9):
		var l := Boards.make(index)
		for attempt in 3:
			var lines := _right_position(l, rng)
			if Rules.complete(l, lines):
				continue
			var hint := Hints.next_hint(l, lines)
			_true_here(index, l, lines, said)
			expect(hint["kind"] == "reveal" and hint["text"].contains(str(hint["line"] + 1)), "board %d: a hint names its line" % index)
			var after := Rules.draw(l, lines, hint["line"], hint["arm"], hint["path"])
			expect(Hints.mistake(l, after).is_empty() and (Rules.used(after) > Rules.used(lines) or Rules.joined_count(after) > Rules.joined_count(lines)), "board %d: the step is right and is a step" % index)
		var played := Rules.blank(l)
		while not Rules.complete(l, played):
			var why := _true_here(index, l, played, said)
			played = Rules.draw(l, played, why["line"], why["arm"], played[why["line"]][why["arm"]] + [why["to"]])
	print("  said: ", said)
	expect(said.size() >= 5, "all kinds of reasons were met")
	_by_full_search()
	_mistakes()
	_two_answers()
	_speed()


## The reason at a position, checked against the squares around the end it speaks of.
func _true_here(index: int, l: Dictionary, lines: Array, said: Dictionary) -> Dictionary:
	var why := Hints.reason(l, lines)
	said[why["text"]] = int(said.get(why["text"], 0)) + 1
	var at := Rules.owners(l, lines)
	var end: int = lines[why["line"]][why["arm"]][-1]
	var free: Array = l["near"][end].filter(func(q: int) -> bool: return at[q] < 0 or q == _twin_end(lines, why))
	if why["text"] == Hints.ONE_WAY:
		expect(free.size() == 1, "board %d: one way on means one" % index)
	elif why["text"] != Hints.PLAIN:
		expect(free.size() == why["crossed"].size() + 1 and not why["to"] in why["crossed"], "board %d: every other way is crossed out" % index)
	return why


func _twin_end(lines: Array, why: Dictionary) -> int:
	var line: Array = lines[why["line"]]
	return line[1 - why["arm"]][-1]


## Each line drawn a random part of its right way from both ends.
func _right_position(l: Dictionary, rng: RandomNumberGenerator) -> Array:
	var lines := Rules.blank(l)
	for k in l["answer"].size():
		var way: Array = l["answer"][k]
		var a := rng.randi_range(1, way.size() - 1)
		lines = Rules.draw(l, lines, k, 0, way.slice(0, a))
		var back := way.duplicate()
		back.reverse()
		if rng.randf() < 0.5:
			lines = Rules.draw(l, lines, k, 1, back.slice(0, rng.randi_range(1, way.size() - a)))
	return lines


## On small boards a full search confirms that a crossed square really cannot be finished.
func _by_full_search() -> void:
	var tried := 0
	for index in range(Boards.START, Boards.START + 40, 2) + range(1, 12) + range(210, 214):
		var l := Boards.make(index)
		var lines := Rules.blank(l)
		while not Rules.complete(l, lines):
			var why := Hints.reason(l, lines)
			for to in why["crossed"]:
				tried += 1
				var wrong := Rules.draw(l, lines, why["line"], why["arm"], lines[why["line"]][why["arm"]] + [to])
				expect(not _can_finish(l, wrong, [20000]), "board %d: a crossed square cannot be right" % index)
			lines = Rules.draw(l, lines, why["line"], why["arm"], lines[why["line"]][why["arm"]] + [why["to"]])
	print("  crossed squares checked by full search: ", tried)
	expect(tried >= 20, "enough of them")


func _can_finish(l: Dictionary, lines: Array, budget: Array) -> bool:
	if Rules.complete(l, lines):
		return true
	budget[0] -= 1
	if budget[0] < 0:
		push_error("the search ran out")
		return true
	var at := Rules.owners(l, lines)
	for k in lines.size():
		if Rules.is_joined(lines[k]):
			continue
		for q in l["near"][lines[k][0][-1]]:
			if at[q] < 0 or q == lines[k][1][-1]:
				if _can_finish(l, Rules.draw(l, lines, k, 0, lines[k][0] + [q]), budget):
					return true
		return false
	return false


func _mistakes() -> void:
	var l := Boards.make(Boards.START)
	var way: Array = l["answer"][0]
	for q in l["near"][way[0]]:
		if q == way[1] or l["stop_at"].has(q):
			continue
		var wrong := Rules.draw(l, Rules.blank(l), 0, 0, [way[0], q])
		var hint := Hints.next_hint(l, wrong)
		expect(hint["kind"] == "mistake" and hint["path"] == [way[0]] and hint["cells"] == [way[0]], "a wrong way is led back to where it began")
	expect(Hints.mistake(l, Boards.answer(l)).is_empty(), "the answer has no mistake")


## About half of the boards of 1.0 can be finished in more than one way: no right way is called wrong.
func _two_answers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var others := 0
	var slow := 0
	for index in 110:
		var l := Boards.make(index)
		for attempt in 3:
			var lines := Rules.blank(l)
			for n in rng.randi_range(2, 12):
				var hold := Rules.grab(lines, rng.randi_range(0, l["near"].size() - 1))
				if hold.is_empty():
					continue
				var path: Array = hold["path"]
				for s in 3:
					path = Rules.extend(l, lines, hold["line"], hold["arm"], path, l["near"][path[-1]][rng.randi_range(0, l["near"][path[-1]].size() - 1)])
				lines = Rules.draw(l, lines, hold["line"], hold["arm"], path)
			if Rules.complete(l, lines):
				continue
			var start := Time.get_ticks_usec()
			var hint := Hints.next_hint(l, lines)
			slow = maxi(slow, Time.get_ticks_usec() - start)
			var can := not Hints.finish(l, lines).is_empty()
			expect((hint["kind"] == "mistake") == (not can), "board %d: a mistake is named exactly when the board cannot be finished" % index)
			var after := Rules.draw(l, lines, hint["line"], hint["arm"], hint["path"])
			if can:
				others += int(not Hints.mistake(l, lines).is_empty())
				expect(not Hints.finish(l, after).is_empty(), "board %d: the step leads on" % index)
			else:
				expect(Rules.used(after) < Rules.used(lines) or Rules.joined_count(after) < Rules.joined_count(lines), "board %d: a mistake is shortened" % index)
	print("  other right ways met: %d, slowest %.0f ms" % [others, slow / 1000.0])
	expect(others >= 5 and slow < 1500000, "other ways were met, and no hint keeps anyone waiting")
	var l := Boards.make(0)
	expect(Rules.complete(l, Hints.finish(l, [[[9, 5, 4, 8, 12, 13, 14], [15]], [[0], [6]]])), "the second answer of the first board is found")


func _speed() -> void:
	var worst := 0
	for index in range(510, 660, 7):
		var l := Boards.make(index)
		var lines := Rules.blank(l)
		while not Rules.complete(l, lines):
			var start := Time.get_ticks_usec()
			var hint := Hints.next_hint(l, lines)
			worst = maxi(worst, Time.get_ticks_usec() - start)
			lines = Rules.draw(l, lines, hint["line"], hint["arm"], hint["path"])
	print("  slowest hint: %.1f ms" % (worst / 1000.0))
	expect(worst < 400000, "a hint comes at once")
