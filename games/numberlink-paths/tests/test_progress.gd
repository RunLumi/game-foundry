extends "res://tests/base.gd"
## Saves: what version 1.0 wrote keeps everything done in it, new saves come back whole, damaged ones
## lose only the damaged part.


func _write(data: Variant) -> Dictionary:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data))
	file.close()
	return Progress.load_saved()


func run() -> void:
	expect(Progress.load_saved() == Progress.fresh() and int(Progress.fresh()["level"]) == Boards.START, "a new player begins with the new books")
	_first_version()
	var state := Progress.fresh()
	var l := Boards.make(Boards.START)
	state = Progress.with_lines(state, Rules.draw(l, state["lines"], 0, 0, l["answer"][0].slice(0, 2)))
	state = Progress.with_level(state, 300)
	expect(Progress.is_begun(state, Boards.START) and not Progress.is_begun(state, 300), "a board one leaves is kept")
	expect(Progress.save(state) and Progress.load_saved() == state, "a save comes back whole")
	var back := Progress.with_level(state, Boards.START)
	expect(back["lines"][0][0].size() == 2 and not back["kept"].has(str(Boards.START)), "and so does the board")
	for bad in ["", "{", "[]", "null", {"version": 9}, {"version": 3}, {"version": 3, "level": 1e9}, {"version": 3, "level": "x", "lines": 4, "kept": 3}]:
		expect(_write(bad)["lines"].size() > 0, "a damaged save does no harm: %s" % str(bad))
	var half := _write({"version": 3, "level": 300, "unlocked": 40, "lines": [[1]], "kept": {"110": [[[0]]], "x": 1, "5": Rules.blank(Boards.make(5))}})
	expect(int(half["level"]) == 300 and int(half["unlocked"]) == 40 and half["kept"].keys() == ["5"], "only the damaged parts go")
	expect(Progress.next_open(Progress.fresh(), Boards.START) == Boards.START + 1, "next comes the next board")
	Milestones.record(str(Boards.START + 1), Boards.COUNT)
	expect(Progress.next_open(Progress.fresh(), Boards.START) == Boards.START + 2, "done ones are passed over")
	expect(Progress.next_open(Progress.fresh(), 209) == Boards.START, "a book goes round")


func _first_version() -> void:
	expect(int(_write({"version": 2, "level": 0, "unlocked": 1, "entries": []})["level"]) == Boards.START, "someone who never solved a board begins anew")
	var l := Boards.make(30)
	var painted: Array = range(l["w"] * l["h"]).map(func(_c: int) -> int: return 0)
	for k in l["answer"].size():
		for c in l["answer"][k]:
			painted[c] = k + 1
	var old := _write({"version": 2, "level": 30, "unlocked": 31, "entries": painted})
	expect(int(old["level"]) == 30 and Progress.is_done(old, 29) and not Progress.is_done(old, 30), "boards passed in 1.0 are done")
	expect(Rules.complete(l, old["lines"]), "painted squares become tracks")
	for c in range(painted.size()):
		if not l["stop_at"].has(c) and c % 3 == 0:
			painted[c] = 0
	old = _write({"version": 2, "level": 30, "unlocked": 31, "entries": painted})
	expect(Rules.checked(l, old["lines"]) == old["lines"] and Progress.done_in_book(old, 4) == 30, "half painted ones too, as far as they are plain")
	for bad in [null, "x", [1, 2], range(999)]:
		expect(int(_write({"version": 2, "level": 30, "unlocked": 31, "entries": bad})["level"]) == 30, "a damaged board of 1.0 opens empty")
