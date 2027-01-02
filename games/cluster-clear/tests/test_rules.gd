extends "res://tests/harness.gd"
## Groups, falling, closing up, points and reading a tray back from a file.


func run() -> void:
	label = "rules"
	# Columns from the left, each from the bottom up.
	var tray := [[0, 1, 1], [0, 0, 1], [2], [1, 2]]
	expect(Rules.group_at(tray, Vector2i(0, 0)).size() == 3, "an L of three is one group")
	expect(Rules.group_at(tray, Vector2i(0, 1)).size() == 3, "the ones join over the columns")
	expect(Rules.group_at(tray, Vector2i(2, 0)).size() == 1, "a piece alone among others is a group of one")
	expect(Rules.group_at(tray, Vector2i(3, 1)).size() == 1, "corners do not join")
	expect(Rules.group_at(tray, Vector2i(9, 0)).is_empty() and Rules.group_at(tray, Vector2i(0, 7)).is_empty(),
		"outside the tray there is nothing")
	expect(Rules.groups(tray).size() == 2, "two groups can be taken (%d)" % Rules.groups(tray).size())
	var after := Rules.take(tray, Rules.group_at(tray, Vector2i(0, 0)))
	expect(Rules.equal(after, [[1, 1], [1], [2], [1, 2]]), "the pieces above fall (%s)" % str(after))
	var closed := Rules.take([[0, 0], [1]], Rules.group_at([[0, 0], [1]], Vector2i(0, 0)))
	expect(Rules.equal(closed, [[1]]), "an emptied column is taken out and the rest moves left")
	expect(Rules.equal(tray, [[0, 1, 1], [0, 0, 1], [2], [1, 2]]), "taking does not change the tray given")
	expect(Rules.has_group(tray) and not Rules.has_group([[0, 1], [1, 0]]), "a chequer has no group")
	expect(not Rules.has_group([]), "an empty tray has no group")
	expect(Rules.pieces(tray) == 9, "nine pieces")
	expect(Rules.counts(tray) == ([3, 4, 2, 0, 0] as Array[int]), "counted by kind %s" % str(Rules.counts(tray)))
	expect(Rules.alone([[0, 0], [1]]) == ([1] as Array[int]), "a single piece of a kind is named")
	expect(Rules.alone([]).is_empty(), "nothing is alone in an empty tray")
	expect(Rules.points(2) == 2 and Rules.points(6) == 30 and Rules.points(1) == 0 and Rules.points(0) == 0, "points")
	expect(Rules.is_tray([[0, 4], [2.0]], 7, 9), "a tray from a file has whole numbers as floats")
	for bad in [null, 3, [[]], [[5]], [[-1]], [[0.5]], [["0"]], [[0], [0], [0], [0], [0], [0], [0], [0]], [[0, 0, 0, 0, 0, 0, 0, 0, 0, 0]]]:
		expect(not Rules.is_tray(bad, 7, 9), "refused: %s" % str(bad))
