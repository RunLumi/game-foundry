extends "res://tests/base.gd"
## Moves on the real scene: taps and pulls by touch, the far end of a line, a refused tap, a second
## press during a slide, and undo of a three-tile push in one press.

const I18n = preload("res://scripts/i18n.gd")
const BAD_LINE := "Only tiles in line with the gap can move."


func run() -> void:
	var g := await open_game()
	await _tap_beside_gap(g)
	await _pulls(g)
	await _refused(g)
	await _far_end_and_undo(g)
	await _second_press(g)
	await close_game(g)


func _tap_beside_gap(g: Node) -> void:
	var pair := gap_and_neighbor(g)
	expect(pair.size() == 2, "board 1 has a tile beside the gap")
	if pair.size() != 2:
		return
	var before: Array = g.part["entries"].duplicate()
	var moves: int = g.part["moves"]
	await touch(g, center(g, pair[1]), center(g, pair[1]), 0)
	expect(g.part["entries"] == Rules.push(g.tray["n"], before, pair[1]), "a tap beside the gap slides that tile in")
	expect(int(g.part["moves"]) == moves + 1, "the slide counts one move (%d)" % int(g.part["moves"]))


func _pulls(g: Node) -> void:
	var pitch: float = g.board.pitch()
	for case in [["short pull springs back", 0.2, false], ["pull past a third moves", 0.6, true], ["pull the wrong way does nothing", -0.6, false]]:
		await place(g, Rules.push(g.tray["n"], g.tray["goal"], g.tray["n"] * g.tray["n"] - 2))
		var pair := gap_and_neighbor(g)
		if pair.size() != 2:
			expect(false, "%s: no tile beside the gap" % case[0])
			continue
		var gap_at := center(g, pair[0])
		var at := center(g, pair[1])
		var way := (gap_at - at).normalized()
		var before: Array = g.part["entries"].duplicate()
		await touch(g, at, at + way * pitch * float(case[1]), 6)
		if case[2]:
			expect(g.part["entries"] != before, "%s: the tiles move" % case[0])
		else:
			expect(g.part["entries"] == before and int(g.part["moves"]) == 0, "%s" % case[0])
		if not case[2]:
			expect(int(g.part["moves"]) == 0 and g.part["back"].is_empty(), "%s: no step is kept" % case[0])


func _refused(g: Node) -> void:
	var n: int = g.tray["n"]
	await place(g, Rules.push(n, g.tray["goal"], n * n - 2))
	var gap: int = g.part["entries"].find(0)
	var far := -1
	for cell in n * n:
		if Rules.line(n, g.part["entries"], cell).is_empty() and cell != gap:
			far = cell
			break
	expect(far >= 0, "a cell out of line with the gap exists")
	if far < 0:
		return
	var before: Array = g.part["entries"].duplicate()
	await touch(g, center(g, far), center(g, far), 0)
	expect(g.part["entries"] == before, "a tap out of line moves nothing")
	expect(say(g) == I18n.t(BAD_LINE), "a tap out of line says why: \"%s\"" % say(g))


func _far_end_and_undo(g: Node) -> void:
	var n: int = g.tray["n"]
	var start: Array = Rules.push(n, g.tray["goal"], n * (n - 1))
	await place(g, start)
	var far := n * n - 1
	var expected: Array = Rules.push(n, start, far)
	await touch(g, center(g, far), center(g, far), 0)
	expect(g.part["entries"] == expected, "the far end of the line moves the whole line")
	expect(int(g.part["moves"]) == n - 1, "a line of %d tiles counts %d moves (%d)" % [n - 1, n - 1, int(g.part["moves"])])
	g.undo_button.pressed.emit()
	expect(g.part["entries"] == start and int(g.part["moves"]) == 0 and g.part["back"].is_empty(),
		"undo of a %d-tile push restores the tiles and the count in one press" % (n - 1))


func _second_press(g: Node) -> void:
	var start: Array = Rules.push(g.tray["n"], g.tray["goal"], g.tray["n"] * g.tray["n"] - 2)
	await place(g, start)
	var first: int = legal_cells(g)[0]
	await touch(g, center(g, first), center(g, first), 0)
	expect(g.board._slide != null and g.board._slide.is_running(), "the first slide is still running when the second press comes")
	var second := -1
	for cell in legal_cells(g):
		if cell != g.part["back"][-1]:
			second = cell
			break
	expect(second >= 0, "a second legal slide exists")
	await touch(g, center(g, second), center(g, second), 0)
	expect(g.part["back"].size() == 2, "a second press during the slide is not lost (%d steps back)" % g.part["back"].size())
	expect(g.part["entries"] == Rules.push(g.tray["n"], Rules.push(g.tray["n"], start, first), second),
		"both slides are on the board after a fast second press")
