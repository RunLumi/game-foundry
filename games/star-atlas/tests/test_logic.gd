extends SceneTree
## No board of the game needs a guess. All 871 (five books of 100, 371 boards of the days) are
## solved here with the five reasons of logic.gd alone; the result must be the stored solution, a
## separate search must find no other, and the hardest reason must be the one the book promises.
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
## Allowed hardest reasons (index in Logic.NAMES) per book after the mixed one.
const PROMISED := {1: [1], 2: [2], 3: [3], 4: [3, 4]}
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var tally := {}
	var seen := {}
	for index in Boards.COUNT + Boards.DAY_COUNT:
		var level := Boards.make(index)
		var result := Logic.solve(level)
		expect(Rules.valid_level(level), "board %d has connected regions" % index)
		expect(result["complete"] and Rules.stars(result["entries"]) == Boards.queens(index), "board %d is solved by reasons alone" % index)
		expect(Rules.count_solutions(level, 2) == 1, "board %d has one solution" % index)
		expect(not seen.has(level["regions"]), "board %d comes only once" % index)
		seen[level["regions"]] = true
		var book := Boards.book_of(index) if index < Boards.COUNT else _day_book(index - Boards.COUNT)
		expect(book == 0 or result["hardest"] in PROMISED[book], "board %d: hardest reason %s fits book %s" % [index, Logic.NAMES[result["hardest"]], Boards.NAMES[book]])
		var key := "%s %dx%d %s" % [Boards.NAMES[book] if index < Boards.COUNT else "day " + Boards.NAMES[book], level["size"], level["size"], Logic.NAMES[result["hardest"]]]
		tally[key] = int(tally.get(key, 0)) + 1
	_days()
	for key in tally:
		print("  ", key, ": ", tally[key])
	print("logic checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _day_book(day: int) -> int:
	for k in Boards.WEEK.size():
		if day < Boards.WEEK[k][0].size():
			return k + 1
		day -= Boards.WEEK[k][0].size()
	return -1


## A date always gives the same board, of the kind its weekday promises, and 53 weeks repeat none.
func _days() -> void:
	expect(Boards.weekday("2026-12-31") == 3, "31 December 2026 is a Thursday")
	var used := {}
	var start := int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00"))
	for d in 53 * 7:
		var date := Time.get_date_string_from_unix_time(start + d * 86400)
		var index := Boards.day_index(date)
		expect(index >= Boards.COUNT and index < Boards.COUNT + Boards.DAY_COUNT, "%s has a board" % date)
		expect(_day_book(index - Boards.COUNT) == Boards.DAY_BOOKS[d % 7], "%s has the board of its weekday" % date)
		expect(not used.has(index), "%s brings a board that was not there this year" % date)
		used[index] = true
