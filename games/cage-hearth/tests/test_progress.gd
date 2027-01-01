extends "res://tests/base.gd"
## Saves: 1.0 files load with everything done in them, bad parts are dropped alone, nothing is lost
## on the way through the file.


func run() -> void:
	# exactly what version 1.0.0 wrote
	var old := {"version": 1, "level": 6, "unlocked": 8, "entries": [1, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4]}
	var state := Progress.validated(JSON.parse_string(JSON.stringify(old)))
	expect(state["level"] == 6 and state["entries"] == old["entries"], "a 1.0 save opens on its board with its numbers")
	expect(state["notes"] == Rules.blank(Boards.make(6)) and state["kept"] == {}, "without notes")
	expect(range(7).all(func(i: int) -> bool: return Progress.is_done(state, i)) and not Progress.is_done(state, 7), "the boards before are done")
	expect(Progress.done_in_book(state, 0) == 7 and Progress.next_open(state, 6) == 7, "and counted")
	FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
	var g := await open_game()
	expect(int(g.state["level"]) == 6 and int(g.state["entries"][5]) == 2, "the game itself opens it")
	g.open_board(450)
	press(g, 48, 7)
	await close_game(g)
	var again := Progress.load_saved()
	expect(again["level"] == 450 and again["entries"][48] == 7 and again["kept"]["6"]["entries"] == old["entries"], "both boards are in the file")
	expect(Progress.done_in_book(again, 0) == 7, "the old boards stay done")

	for bad in [null, 7, [], {}, {"version": 2}, {"version": 1, "level": 0.5}, {"version": 1, "level": -1, "unlocked": 999}]:
		var got := Progress.validated(bad)
		expect(got["level"] == 0 and got["unlocked"] == 1 and got["entries"].size() == 16, "nonsense starts fresh: %s" % str(bad))
	var mixed := again.duplicate(true)
	mixed["notes"] = [900]
	mixed["entries"][0] = 9
	mixed["kept"]["6"]["entries"] = "x"
	mixed["kept"]["9999"] = {}
	mixed["kept"]["abc"] = {}
	var got := Progress.validated(mixed)
	expect(got["level"] == 450 and got["entries"] == Rules.blank(Boards.make(450)) and got["notes"] == got["entries"], "a bad board is emptied")
	expect(got["unlocked"] == 8 and not got["kept"].has("9999") and not got["kept"].has("abc"), "the rest is kept")
	expect(Progress.save(again) and Progress.load_saved() == again, "a round trip changes nothing")
	for text in ["", "{", "[1,2"]:
		FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE).store_string(text)
		expect(Progress.load_saved()["level"] == 0, "a broken file starts fresh")
	_books()


func _books() -> void:
	expect(Boards.LENGTH.reduce(func(a: int, b: int) -> int: return a + b, 0) == Boards.COUNT, "the books hold all boards")
	expect(Boards.DAY_LENGTH.reduce(func(a: int, b: int) -> int: return a + b, 0) == Boards.DAY_COUNT, "and the days theirs")
	for book in 4:
		for index in [Boards.FIRST[book], Boards.FIRST[book] + Boards.LENGTH[book] - 1]:
			expect(Boards.book_of(index) == book and Boards.make(index)["size"] == book + 4, "board %d is in book %d" % [index, book])
	var keys := {}
	for index in Boards.COUNT + Boards.DAY_COUNT:
		keys[JSON.stringify(Boards.make(index)["cages"])] = true
	expect(keys.size() == Boards.COUNT + Boards.DAY_COUNT, "no board comes twice")
	expect(Boards.weekday("2026-12-28") == 0 and Boards.weekday("2027-01-03") == 6, "weekdays are right")
	var used := {}
	var start := int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00"))
	for day in 20 * 7:
		var date := Time.get_date_string_from_unix_time(start + day * 86400)
		var index := Boards.day_index(date)
		expect(int(Boards.make(index)["size"]) == Boards.DAY_BOOKS[day % 7] + 4, "%s has the size of its weekday" % date)
		expect(not used.has(index), "%s brings a new board" % date)
		used[index] = true
