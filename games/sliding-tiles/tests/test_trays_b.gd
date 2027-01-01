extends "res://tests/test_trays.gd"
## Part 2 of the books check: the 800 days of the board of the day. Helpers come from test_trays.gd.


func _initialize() -> void:
	_check_days()
	print("test_trays_b.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_days() -> void:
	var expected_weekday := 4
	var y := 2027
	var m := 1
	var d := 1
	for i in DAYS:
		var key := "%04d-%02d-%02d" % [y, m, d]
		var wd: int = Trays.weekday(key)
		expect(wd == (4 + i) % 7, "weekday of %s" % key)
		var board: Dictionary = Trays.day(key)
		var n: int = Trays.DAY_SIDES[wd]
		expect(board.get("n") == n, "day %s has side %d for its weekday" % [key, n])
		expect(board.get("index") == -1 and board.get("book") == -1, "day %s is not in a book" % key)
		expect(board.get("minimum") == 0, "day %s has no verified minimum" % key)
		var kind: String = board.get("kind")
		expect(kind == "rows" if wd != Trays.FRIDAY else Trays.GOALS.slice(1).has(kind), "day %s goal kind" % key)
		var target: Array = board.get("goal")
		var start: Array = board.get("start")
		expect(Rules.valid(n, start) and Rules.valid(n, target), "day %s boards are valid" % key)
		expect(target == Trays.goal(n, kind) and target[target.size() - 1] == 0, "day %s goal is right" % key)
		expect(Rules.solvable(n, start, target), "day %s is solvable" % key)
		expect(not Rules.complete(start, target), "day %s starts unsolved" % key)
		expect(Trays.day(key) == board, "day %s is the same when asked again" % key)
		var next := _next_day(y, m, d)
		y = next[0]
		m = next[1]
		d = next[2]
	expect(expected_weekday == Trays.weekday("2027-01-01"), "2027-01-01 is a Friday")
	expect(Trays.weekday("2027-01-04") == 0, "2027-01-04 is a Monday")


func _next_day(y: int, m: int, d: int) -> Array:
	var days: int = MONTH_DAYS[m - 1]
	if m == 2 and (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)):
		days = 29
	if d < days:
		return [y, m, d + 1]
	if m < 12:
		return [y, m + 1, 1]
	return [y + 1, 1, 1]


## True when `target` is reachable from `entries` in at most `left` slides; never steps back
## to the cell the previous slide came from. Manhattan distance prunes the search.
