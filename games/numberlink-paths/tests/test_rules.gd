extends "res://tests/base.gd"
## The rules without a screen: taking hold, drawing, sliding back, cutting, joining from both ends,
## tapping in straight lines, and reading saved lines.


func run() -> void:
	_drawing()
	_cutting()
	_both_ends()
	_straight()
	_saved()
	_random_strokes()


## 4 wide: 1 from 0 to 3, 2 from 4 to 7, squares 8 to 11 belong to 2's way round.
func _level() -> Dictionary:
	return Boards.parse("4x3 0:111;4:2101210")


func _drawing() -> void:
	var l := _level()
	var lines := Rules.blank(l)
	expect(lines == [[[0], [3]], [[4], [7]]] and Rules.joined_count(lines) == 0, "an empty board has its stops only")
	var hold := Rules.grab(lines, 0)
	expect(hold == {"line": 0, "arm": 0, "path": [0]} and Rules.grab(lines, 5).is_empty(), "a stop can be held, an empty square not")
	var path: Array = [0]
	for c in [1, 2]:
		path = Rules.extend(l, lines, 0, 0, path, c)
	expect(path == [0, 1, 2], "the track follows the finger")
	expect(Rules.extend(l, lines, 0, 0, path, 1) == [0, 1], "sliding back shortens it")
	expect(Rules.extend(l, lines, 0, 0, path, 7) == [0, 1, 2, 6], "a jump to a foreign stop ends beside it")
	expect(Rules.extend(l, lines, 0, 0, [0], 4) == [0], "a foreign stop cannot be entered")
	expect(Rules.extend(l, lines, 0, 0, [0], 5) == [0, 1, 5], "a cut corner goes round by the free square")
	path = Rules.extend(l, lines, 0, 0, path, 3)
	var after := Rules.draw(l, lines, 0, 0, path)
	expect(after[0] == [[0, 1, 2, 3], []] and Rules.is_joined(after[0]), "reaching the twin joins the line")
	expect(Rules.extend(l, lines, 0, 0, path, 7) == path, "a joined line does not grow on")
	expect(lines == Rules.blank(l), "what was given is unchanged")
	expect(not Rules.complete(l, after), "joined lines alone are not enough")
	expect(Rules.complete(l, Boards.answer(l)), "the answer is")


func _cutting() -> void:
	var l := _level()
	var lines := Rules.draw(l, Rules.blank(l), 0, 0, [0, 1, 2, 3])
	var over := Rules.draw(l, lines, 1, 0, [4, 5, 1])
	expect(over[0] == [[0], [3, 2]], "a track drawn over is cut, both ends stay (%s)" % str(over[0]))
	expect(Rules.draw(l, lines, 1, 0, [4, 5])[0] == lines[0], "and is whole again when the finger slides back")
	var held := Rules.grab(lines, 2)
	expect(held == {"line": 0, "arm": 0, "path": [0, 1, 2]}, "a joined track is held in the middle")
	expect(Rules.draw(l, lines, 0, 0, [0, 1, 2, 6])[0] == [[0, 1, 2, 6], [3]], "and led another way from there")
	expect(Rules.grab(lines, 3) == {"line": 0, "arm": 1, "path": [3]}, "its far stop begins it anew")
	expect(Rules.draw(l, lines, 0, 1, [3, 2])[0] == [[0], [3, 2]], "from there")


func _both_ends() -> void:
	var l := _level()
	var lines := Rules.draw(l, Rules.blank(l), 1, 0, [4, 8, 9])
	lines = Rules.draw(l, lines, 1, 1, [7, 11])
	expect(lines[1] == [[4, 8, 9], [7, 11]], "a line grows from both stops")
	var met := Rules.draw(l, lines, 1, 1, [7, 11, 10, 9])
	expect(met[1] == [[4, 8, 9, 10, 11, 7], []], "and is one when the ends meet (%s)" % str(met[1]))
	met = Rules.draw(l, lines, 1, 0, [4, 5, 6, 10, 11])
	expect(met[1] == [[4, 5, 6, 10, 11, 7], []], "from either side")


func _straight() -> void:
	var l := _level()
	var lines := Rules.blank(l)
	expect(Rules.straight(l, lines, 0, 0, 2) == [0, 1, 2], "a tap in a straight line draws up to it")
	expect(Rules.straight(l, lines, 0, 0, 3) == [0, 1, 2, 3], "also to the twin")
	expect(Rules.straight(l, lines, 1, 0, 6) == [4, 5, 6] and Rules.straight(l, lines, 1, 0, 10).is_empty(), "never round a corner")
	expect(Rules.straight(l, lines, 0, 0, 8).is_empty(), "nor over another line's stop")


func _saved() -> void:
	var l := _level()
	var good := Rules.draw(l, Rules.blank(l), 1, 0, [4, 8, 9])
	var read: Variant = JSON.parse_string(JSON.stringify(good))
	expect(Rules.checked(l, read) == good, "saved lines come back")
	expect(Rules.checked(l, JSON.parse_string(JSON.stringify(Boards.answer(l)))) == Boards.answer(l), "also joined ones")
	for bad in [null, [], [[[0], [3]]], [[[0], [3]], [[4, 9], [7]]], [[[0, 1], [3]], [[4, 5, 1], [7]]], [[[1], [3]], [[4], [7]]],
			[[[0], []], [[4], [7]]], [[[0, 1.5], [3]], [[4], [7]]], [[[0, 1, 2, 3], [3]], [[4], [7]]], [[[0, -1], [3]], [[4], [7]]], [[[0], [3, 7]], [[4], [7]]],
			[[["a"], [3]], [[4], [7]]], [[[0], 3], [[4], [7]]]]:
		expect(Rules.checked(l, bad).is_empty(), "damaged lines are refused: %s" % str(bad))


## Whatever a finger does, the lines stay lines: saved and read back they are the same.
func _random_strokes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for index in [3, 110, 240, 400, 520, 659, 1000]:
		var l := Boards.make(index)
		var all: int = l["w"] * l["h"]
		var lines := Rules.blank(l)
		for stroke in 60:
			var hold := Rules.grab(lines, rng.randi_range(0, all - 1))
			if hold.is_empty():
				continue
			var path: Array = hold["path"]
			var at: int = path[-1]
			var before := lines
			for n in rng.randi_range(1, 14):
				at = l["near"][at][rng.randi_range(0, l["near"][at].size() - 1)] if rng.randf() < 0.85 else rng.randi_range(0, all - 1)
				path = Rules.extend(l, before, hold["line"], hold["arm"], path, at)
				lines = Rules.draw(l, before, hold["line"], hold["arm"], path)
				if Rules.checked(l, lines) != lines:
					expect(false, "board %d: %s drawn over %s gives %s" % [index, str(path), str(before), str(lines)])
					return
		expect(true, "board %d" % index)
