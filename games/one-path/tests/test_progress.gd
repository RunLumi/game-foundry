extends "res://tests/base.gd"
## Saves: those of version 1.0, unfinished boards, damaged files, finished books.


func run() -> void:
	# A save of version 1.0: board 37 open with four dots met, 37 boards unlocked.
	var way: Array = Boards.make(36)["path"]
	var old := {"version": 1, "level": 36, "unlocked": 37, "path": way.slice(0, 4)}
	var state := Progress.validated(JSON.parse_string(JSON.stringify(old)))
	expect(int(state["level"]) == 36 and state["path"] == way.slice(0, 4), "a 1.0 save opens on its board with its path")
	expect(Progress.done_in_book(state, 5) == 36 and Progress.is_done(state, 35) and not Progress.is_done(state, 36), "and everything done stays done")
	expect(Progress.done_in_book(state, 0) == 0 and Progress.next_open(state, 36) == 37, "in its own book only, and Next goes on from there")
	expect(int(Progress.fresh()["level"]) == Boards.START, "a new player begins with the first sign")
	# Leaving a board keeps its path, a finished or empty one keeps nothing.
	var moved := Progress.with_level(state, 250)
	expect(int(state["level"]) == 36 and state["kept"].is_empty(), "the old state is not changed")
	expect(moved["kept"].has("36") and Progress.is_begun(moved, 36), "an unfinished board is kept")
	var back := Progress.with_level(moved, 36)
	expect(back["path"] == way.slice(0, 4) and not back["kept"].has("36"), "and comes back with its path")
	expect(Progress.with_level(Progress.with_path(state, way), 3)["kept"].is_empty(), "a finished board is not kept")
	# Damaged files lose the damaged part only.
	for bad in [null, 7, "x", {}, {"version": 2}, {"version": 1, "level": 9999}, {"version": 1, "level": -1}]:
		expect(int(Progress.validated(bad)["level"]) == Boards.START, "a damaged save opens the first sign: %s" % str(bad))
	var half := Progress.validated({"version": 1, "level": 36, "unlocked": 37, "path": [0, 0], "kept": {"5": [99], "x": [], "7": [Boards.make(7)["path"][0]], "900": []}})
	expect(int(half["level"]) == 36 and half["path"].is_empty(), "a wrong path gives an empty board, not a lost save")
	expect(half["kept"].keys() == ["7"] and int(half["unlocked"]) == 37, "only the good parts of a save stay")
	Progress.save(state)
	expect(Progress.load_saved() == state, "a save reads back the same")
	for i in range(230, 330):
		Milestones.record(str(i), Boards.COUNT)
	expect(Progress.next_open(state, 250) == -1 and Progress.done_in_book(state, 1) == 100, "a finished book is finished")
	Milestones.clear_all()
