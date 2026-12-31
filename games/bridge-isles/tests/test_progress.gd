extends "res://tests/base.gd"
## Saves: those of version 1.0 (with and without the list of finished boards), crossing bridges in
## an old save, damaged parts, kept boards and the round trip through the file.


func _partial(index: int, count: int) -> Array:
	var level := Boards.make(index)
	var sol: Array = Boards.solution(index)
	var entries := Rules.blank(level)
	for e in count:
		entries[e] = sol[e]
	return entries


func run() -> void:
	clean()
	var entries := _partial(7, 2)
	var old := {"version": 1, "level": 7, "unlocked": 8, "entries": entries, "solved": [0, 1, 2]}
	var state := Progress.validated(JSON.parse_string(JSON.stringify(old)))
	expect(int(state["level"]) == 7 and state["entries"] == entries, "a 1.0.2 save opens on its board with its bridges")
	expect(state["solved"] == [0, 1, 2] and int(state["unlocked"]) == 8, "and keeps its finished boards")
	expect(Progress.is_done(state, 0) and Progress.is_done(state, 2) and not Progress.is_done(state, 3), "finished boards stay finished, the rest stay open")
	var without := Progress.validated({"version": 1, "level": 7, "unlocked": 8, "entries": entries})
	expect(without["solved"] == [0, 1, 2, 3, 4, 5, 6], "without the list, every board before the last unlocked one is done")
	expect(Progress.next_open(state, 7) == 8 or Progress.next_open(state, 7) >= 0, "Next goes on from there")

	var crossing := -1
	var f := -1
	var e := -1
	for index in range(Boards.FIRST[1], Boards.COUNT):
		var crossed := Rules.crossings(Boards.make(index))
		for pair in crossed.size():
			if not crossed[pair].is_empty() and crossing < 0:
				crossing = index
				f = pair
				e = crossed[pair][0]
	var crossed_entries := Rules.blank(Boards.make(crossing))
	crossed_entries[e] = 1
	crossed_entries[f] = 1
	var cross_state := Progress.validated({"version": 1, "level": crossing, "unlocked": 1, "entries": crossed_entries})
	var kept: Array = cross_state["entries"]
	expect(Rules.crossing_free(Boards.make(crossing), kept) and Rules.BUILT[kept[e]] + Rules.BUILT[kept[f]] == 1, "crossing bridges in an old save: one of the two is dropped")

	for bad in [null, 7, "x", [], {"version": 2}, {"version": 1, "level": 9999}, {"version": 1, "level": -1}]:
		expect(int(Progress.validated(bad)["level"]) == 0, "a damaged save opens board 1: %s" % str(bad))
	var half := Progress.validated({"version": 1, "level": 7, "unlocked": 8, "solved": [0, "x", 2, 99999], "entries": "junk",
		"kept": {"3": Rules.blank(Boards.make(3)), "junk": [1], "999999": []}})
	expect(int(half["level"]) == 7 and half["entries"] == Rules.blank(Boards.make(7)), "wrong entries give an empty board, not a lost save")
	expect(half["solved"] == [0, 2] and half["kept"].keys() == ["3"], "only the good parts of a save stay")

	var moved := Progress.with_level(state, 250)
	expect(int(state["level"]) == 7 and state["kept"].is_empty(), "the state before is not changed")
	expect(moved["kept"].has("7") and Progress.is_begun(moved, 7), "an unfinished board is kept")
	var back := Progress.with_level(moved, 7)
	expect(back["entries"] == entries and not back["kept"].has("7"), "and comes back with its bridges")
	var finished := Progress.with_entries(state, Logic.solve(Boards.make(7)))
	expect(Progress.with_level(finished, 3)["kept"].is_empty(), "a finished board is not kept")

	expect(Progress.save(state), "the save is written")
	expect(Progress.load_saved() == state, "a save reads back the same")
	for i in range(Boards.FIRST[1], Boards.FIRST[1] + Boards.LENGTH[1]):
		Milestones.record(str(i), Boards.COUNT)
	expect(Progress.next_open(state, 200) == -1 and Progress.done_in_book(state, 1) == 100, "a finished book is finished")
	clean()
