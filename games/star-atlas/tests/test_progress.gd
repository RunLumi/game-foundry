extends "res://tests/base.gd"
## Saves: those of version 1.0, unfinished boards, damaged files, finished books.


func _entries(level: Dictionary, queens: Array, crosses: Array = []) -> Array:
	var out := Rules.blank(level)
	for i in queens:
		out[i] = Rules.QUEEN
	for i in crosses:
		out[i] = Rules.CROSS
	return out


func run() -> void:
	# A save of version 1.0: board 37 open with two stars, 37 boards unlocked.
	var level := Boards.make(36)
	var entries := _entries(level, Boards.queens(36).slice(0, 2), [])
	var old := {"version": 1, "level": 36, "unlocked": 37, "entries": entries}
	var state := Progress.validated(JSON.parse_string(JSON.stringify(old)))
	expect(int(state["level"]) == 36 and state["entries"] == entries, "a 1.0 save opens on its board with its stars")
	expect(Progress.done_count(state) == 36 and Progress.is_done(state, 35) and not Progress.is_done(state, 36), "and everything done stays done")
	expect(Progress.next_open(state, 36) == 37, "Next goes on from there")
	# Ten boards of 1.0 were replaced: their old marks are dropped, what was done stays done.
	var solved_old := {"version": 1, "level": 15, "unlocked": 17, "entries": Rules.blank(Boards.make(15)).map(func(_v: int) -> int: return 1)}
	var clean_board := Progress.validated(solved_old)
	expect(clean_board["entries"] == Rules.blank(Boards.make(15)) and Progress.is_done(clean_board, 15), "a replaced board opens empty and done")
	expect(Progress.validated(solved_old.merged({"kept": {}}))["entries"] == solved_old["entries"], "marks made in 1.1 on such a board stay")
	# Leaving a board keeps its marks, a finished or empty one keeps nothing.
	var moved := Progress.with_level(state, 250)
	expect(int(state["level"]) == 36 and state["kept"].is_empty(), "the old state is not changed")
	expect(moved["kept"].has("36") and Progress.is_begun(moved, 36), "an unfinished board is kept")
	var back := Progress.with_level(moved, 36)
	expect(back["entries"] == entries and not back["kept"].has("36"), "and comes back with its marks")
	expect(Progress.with_level(Progress.with_entries(state, _entries(level, Boards.queens(36))), 3)["kept"].is_empty(), "a finished board is not kept")
	# Damaged files lose the damaged part only.
	for bad in [null, 7, "x", {}, {"version": 2}, {"version": 1, "level": 9999}, {"version": 1, "level": -1}]:
		expect(int(Progress.validated(bad)["level"]) == 0, "a damaged save opens board 1: %s" % str(bad))
	var half := Progress.validated({"version": 1, "level": 36, "unlocked": 37, "entries": [1], "kept": {"5": [9], "x": [], "7": Rules.blank(Boards.make(7)), "900": []}})
	expect(int(half["level"]) == 36 and half["entries"] == Rules.blank(level), "wrong entries give an empty board, not a lost save")
	expect(half["kept"].keys() == ["7"] and int(half["unlocked"]) == 37, "only the good parts of a save stay")
	Progress.save(state)
	expect(Progress.load_saved() == state, "a save reads back the same")
	# A finished book has no next board.
	for i in range(100, 200):
		Milestones.record(str(i), Boards.COUNT)
	expect(Progress.next_open(state, 150) == -1 and Progress.done_in_book(state, 1) == 100, "a finished book is finished")
	Milestones.clear_all()
