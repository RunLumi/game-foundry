extends "res://tests/base.gd"
## The books and the boards of the days: sizes, every board valid and different, islands never side
## by side in books 2 to 5, and the board of a date.


func run() -> void:
	_sizes()
	_boards()
	_days()


func _sizes() -> void:
	expect(Boards.NAMES.size() == 5 and Boards.SIZES.size() == 5 and Boards.LENGTH.size() == 5, "five books")
	expect(Boards.LENGTH.reduce(func(a: int, b: int) -> int: return a + b, 0) == Boards.COUNT, "the books hold all %d boards" % Boards.COUNT)
	for book in 5:
		expect(Boards.FIRST[book] == (0 if book == 0 else Boards.FIRST[book - 1] + Boards.LENGTH[book - 1]), "book %d starts where the one before ends" % book)
		var dims: PackedStringArray = Boards.SIZES[book].split("×")
		var want := [int(dims[0]), int(dims[1])]
		want.sort()
		for index in range(Boards.FIRST[book], Boards.FIRST[book] + Boards.LENGTH[book]):
			var level := Boards.make(index)
			var got := [int(level["cols"]), int(level["rows"])]
			got.sort()
			expect(got == want, "board %d is %s as its book promises (got %s)" % [index + 1, Boards.SIZES[book], str(got)])
	expect(Boards.book_of(0) == 0 and Boards.book_of(179) == 0 and Boards.book_of(180) == 1, "book edges, first books")
	expect(Boards.book_of(579) == 4 and Boards.number_of(180) == 1 and Boards.number_of(579) == 100, "numbers count from 1 in each book")


func _boards() -> void:
	var keys := {}
	var side := []
	for index in Boards.COUNT + Boards.DAY_COUNT:
		var level := Boards.make(index)
		expect(Rules.valid_level(level), "board %d is a valid level" % index)
		var key := JSON.stringify([level["nodes"], level["clues"], level["edges"]])
		expect(not keys.has(key), "board %d is not the same as board %d" % [index, int(keys.get(key, -1))])
		keys[key] = index
		if index >= Boards.FIRST[1] and index < Boards.COUNT:
			for pair in level["edges"]:
				var a: Array = level["nodes"][pair[0]]
				var b: Array = level["nodes"][pair[1]]
				if absi(a[0] - b[0]) + absi(a[1] - b[1]) == 1:
					side.append(index)
	expect(side.is_empty(), "islands are never side by side in books 2 to 5 (boards %s)" % str(side.slice(0, 5)))
	expect(keys.size() == Boards.COUNT + Boards.DAY_COUNT, "all %d boards are different" % (Boards.COUNT + Boards.DAY_COUNT))


func _days() -> void:
	expect(Boards.weekday("2026-12-31") == 3, "31 December 2026 is a Thursday")
	expect(Boards.weekday("2026-12-28") == 0, "28 December 2026 is a Monday")
	var used := {}
	var start := int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00"))
	for d in 53 * 7:
		var date := Time.get_date_string_from_unix_time(start + d * 86400)
		var index := Boards.day_index(date)
		expect(index >= Boards.COUNT and index < Boards.COUNT + Boards.DAY_COUNT, "%s has a board of the days" % date)
		var offset := index - Boards.COUNT
		var book := 0
		for part in Boards.WEEK.size():
			if offset < Boards.WEEK[part][0].size():
				book = part + 1
				break
			offset -= Boards.WEEK[part][0].size()
		expect(book == Boards.DAY_BOOKS[Boards.weekday(date)], "%s has the board of its weekday" % date)
		expect(not used.has(index), "%s brings a board not used in 53 weeks" % date)
		used[index] = true
	expect(Boards.day_index("2026-12-28") == Boards.day_index("2026-12-28"), "a date gives the same board every time")
