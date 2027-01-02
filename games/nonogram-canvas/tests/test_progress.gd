extends "res://tests/base.gd"
## Saves: what version 1.0 wrote keeps everything in it, new saves come back whole, damaged ones lose only
## the damaged part. The same for the tiles.


func _write(path: String, data: Variant) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data))
	file.close()


func _load(data: Variant) -> Dictionary:
	_write(Progress.FILE_PATH, data)
	return Progress.load_saved()


func run() -> void:
	expect(Progress.load_saved() == Progress.fresh(), "a new player begins at the first board")
	var entries := Rules.blank(Boards.make(64))
	entries[3] = 1
	entries[9] = 2
	var old := _load({"version": 1, "level": 64, "unlocked": 70, "entries": entries})
	expect(int(old["level"]) == 64 and old["marks"] == entries and int(old["unlocked"]) == 70, "a save of 1.0 opens its board with its squares")
	expect(Progress.is_done(old, 68) and not Progress.is_done(old, 69), "boards passed in 1.0 are done")
	expect(Progress.done_between(old, 0, 130) == 69, "all 69 of them")
	for index in 130:
		expect(int(_load({"version": 1, "level": index, "unlocked": index + 1, "entries": Boards.make(index)["answer"]})["level"]) == index, "board %d of 1.0 opens" % index)
		expect(Progress.load_saved()["marks"] == Boards.make(index)["answer"], "board %d has the size it had" % index)
	var state := Progress.with_marks(Progress.fresh(), Rules.stroke(Boards.make(0), Progress.fresh()["marks"], 1, 5, 9)["state"])
	state = Progress.with_level(state, 300)
	expect(Progress.is_begun(state, 0) and not Progress.is_begun(state, 300), "a board one leaves is kept")
	expect(Progress.save(state) and Progress.load_saved() == state, "a save comes back whole")
	expect(Progress.with_level(state, 0)["marks"].count(1) == 5, "and so does the board")
	for bad in ["", "{", "[]", "null", {"version": 9}, {"version": 2}, {"version": 1, "level": 200}, {"version": 2, "level": 1e9}, {"version": 2, "level": "x", "marks": 4, "kept": 3}]:
		expect(_load(bad)["marks"].size() == 25, "a damaged save does no harm: %s" % str(bad))
	var half := _load({"version": 2, "level": 300, "unlocked": 40, "marks": "12", "kept": {"140": "xx", "y": 1, "5": "1".repeat(25), "9999": "1"}})
	expect(int(half["level"]) == 300 and int(half["unlocked"]) == 40 and half["kept"].keys() == [5], "only the damaged parts go")
	_next()
	_tiles()


func _next() -> void:
	var fresh := Progress.fresh()
	expect(Progress.next_open(fresh, 0) == Boards.first_of(Boards.MEDIUM), "after the welcome come the pictures of Medium")
	expect(Progress.next_open(fresh, 1) == 2 and Progress.next_open(fresh, 129) == 0, "a shelf goes on, and round")
	expect(Progress.next_open(fresh.merged({"unlocked": 2}, true), 0) == 1, "who played 1.0 goes on in Small")
	Milestones.record("130", Boards.COUNT)
	expect(Progress.next_open(fresh, 0) == 1, "and so does who knows Medium")
	expect(Progress.next_open(fresh, 131) == 132 and Progress.next_open(fresh, 225) == 131, "done ones are passed over")
	expect(Progress.next_open(fresh, Boards.mural_first(1) + 11) == Boards.mural_first(1), "a mural goes round in itself")
	for i in Boards.PER_MURAL:
		Milestones.record(str(Boards.mural_first(1) + i), Boards.COUNT)
	expect(Progress.next_open(fresh, Boards.mural_first(1)) == -1, "until it is done")


func _tiles() -> void:
	expect(Days.load_saved() == {"open": "", "kept": {}, "done": []}, "no tile yet")
	var board := Boards.make(Boards.day_index("2027-01-02"))
	var marks: Array = Rules.stroke(board, Rules.blank(board), 1, 0, 4)["state"]
	expect(Days.save({"open": "2027-01-02", "kept": {"2027-01-02": marks}, "done": ["2026-12-30"]}) and Days.load_saved() == {"open": "2027-01-02", "kept": {"2027-01-02": marks}, "done": ["2026-12-30"]}, "a tile comes back whole")
	for bad in ["", "{", "[1]", {"open": 3, "kept": 4}, {"open": "tomorrow", "kept": {"x": "1", "2027-01-02": "1"}}, {"open": "2027-02-31"}]:
		_write(Days.PATH, bad)
		expect(Days.load_saved() == {"open": "", "kept": {}, "done": []}, "a damaged file does no harm: %s" % str(bad))
	var many := {}
	for d in 430:
		var date := Days.shifted("2027-01-01", d)
		many[date] = Rules.blank(Boards.make(Boards.day_index(date)))
	Days.save({"open": "2027-01-01", "kept": many, "done": []})
	expect(Days.load_saved()["kept"].size() == Days.MOST_KEPT + 1 and Days.load_saved()["kept"].has("2027-01-01"), "more than a year of begun tiles is kept, and always the open one")
	_old_day()


## The unfinished board of the day of 1.0 goes to the shelf.
func _old_day() -> void:
	var entries := Rules.blank(Boards.make(50))
	entries[2] = 1
	_write(Progress.OLD_DAY_PATH, {"date": "2027-01-01", "open": true, "state": {"version": 1, "level": 50, "unlocked": 1, "entries": entries}})
	expect(_load({"version": 1, "level": 3, "unlocked": 4, "entries": Rules.blank(Boards.make(3))})["kept"] == {50: entries}, "it is kept there")
	expect(not FileAccess.file_exists(Progress.OLD_DAY_PATH), "once")
	for bad in ["{", "[]", {"state": 3}, {"state": {"level": 999}}, {"state": {"level": 5, "entries": [1]}}]:
		_write(Progress.OLD_DAY_PATH, bad)
		expect(_load({"version": 1, "level": 3, "unlocked": 4, "entries": Rules.blank(Boards.make(3))})["kept"].is_empty(), "a damaged one does no harm")
