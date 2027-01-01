extends "res://tests/base.gd"
## Saves: what version 1.0 left is taken over, bad parts are dropped alone, nothing is lost on the way
## through the file.
const Says = preload("res://scripts/says.gd")
const Books = preload("res://scripts/level_books.gd")


func _write(path: String, data: Variant) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data))


func run() -> void:
	# exactly what version 1.0 wrote: board 41 open, boards 1 to 40 done by the lock, 77 by the badges
	var entries: Array = range(16).map(func(i: int) -> int: return 3 if i == 5 else 0)
	_write(Progress.OLD_PATH, {"version": 1, "level": 40, "unlocked": 41, "entries": entries})
	_write(Progress.OLD_BADGES, {"solved": range(40).map(func(i: int) -> String: return str(i)) + ["76"]})
	Milestones._loaded = false
	var expected := {}
	for i in range(40) + [76]:
		expected[str(Books.MOVED[i])] = true
	var g := await open_game()
	expect(g.state["done"] == expected and expected.size() > 20, "the boards behind the done ones are done (%d)" % expected.size())
	expect(int(g.state["level"]) == Books.MOVED[40], "the same board is open")
	expect(Milestones.solved_count() == expected.size(), "the badges count the same boards")
	expect(g.state["earned"] == 41 and Says.badges(g.state, Boards.COUNT)[0] == "Badges: First Ten, Quarter Hundred", "badges of 1.0 stay: %s" % str(Says.badges(g.state, Boards.COUNT)))
	expect(FileAccess.file_exists(Progress.FILE_PATH), "the new save is written at once")
	var all := Progress.from_old({"version": 1, "level": 119, "unlocked": 120}, {"solved": range(120)})
	expect(all["done"].size() == 58 and Says.badges(all, Boards.COUNT) == ["Badges: First Ten, Quarter Hundred, Half Hundred, Full Hundred", "92 more boards to the Hundred and Fifty badge."], "all of 1.0: %s" % str(Says.badges(all, Boards.COUNT)))
	expect(JSON.parse_string(FileAccess.get_file_as_string(Progress.OLD_PATH))["level"] == 40.0, "the old file is left alone")
	g.open_board(400)
	var pair := loose_pair(g)
	tap(g, pair[0])
	tap(g, pair[1])
	tap(g, pair[0])
	g._tie()
	var there: Dictionary = g.state.duplicate(true)
	g.open_board(210)
	await close_game(g)
	var again := Progress.load_saved()
	expect(again["level"] == 210 and again["done"] == expected, "the new file has all of it")
	expect(again["kept"]["400"] == {"entries": there["entries"], "knots": there["knots"], "moves": 1}, "and the board one left, with its knot")
	expect(Books.MOVED.size() == 120 and range(58).all(func(i: int) -> bool: return Books.MOVED.has(i)), "every old board has a place")
	for old in [null, 4, {"unlocked": -3}, {"unlocked": 9999, "level": "x"}, {"level": 7}]:
		var got := Progress.from_old(old, {"solved": ["x", "-1", "500", 3]})
		expect(Rules.valid_entries(Boards.make(got["level"]), got["entries"]), "a broken old save gives a playable state: %s" % str(old))

	for bad in [null, 7, [], {}, {"version": 1}, {"version": 2, "level": 0.5}, {"version": 2, "level": -1}, {"version": 2, "level": 450}]:
		expect(Progress.validated(bad) == Progress.fresh(), "nonsense starts fresh: %s" % str(bad))
	_write(Progress.OLD_BADGES, {"solved": ["3", "77", "x"]})
	FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE).store_string("{broken")
	expect(Progress.load_saved()["done"] == {"3": true, "77": true}, "an unreadable save gets its finished boards from the badge file")
	var odd := Progress.open_at(3)
	odd["entries"] = Rules.blank(Boards.make(3))
	odd["entries"][0] = 9
	odd["done"] = {"5": true, "x": true, "999": true}
	odd["kept"] = {"7": {"entries": Boards.solution(7), "knots": [2], "moves": -4}, "8": 3, "-2": {}}
	var kept := Progress.validated(JSON.parse_string(JSON.stringify(odd)))
	expect(kept["level"] == 3 and kept["entries"] == Rules.blank(Boards.make(3)) and kept["done"] == {"5": true}, "a bad part is dropped alone")
	expect(kept["kept"].keys() == ["7"] and kept["kept"]["7"]["entries"] == Boards.solution(7) and kept["kept"]["7"]["moves"] == 0 and not kept["kept"]["7"]["knots"].has(2), "also inside a kept board")
	expect(Progress.next_open(kept, 4) == 6 and Progress.next_open(kept, 59) == 0, "the next open board, going round its book")
