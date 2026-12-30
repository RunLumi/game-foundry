extends SceneTree
## Daily boards: calendar arithmetic (leap day, month and year ends), one board per date,
## the full 2999-board walk with no repeats, negative indexes, the cleared-day list and week
## row, and a solver check that the first 150 daily boards are clearable.
const R = preload("res://scripts/rules.gd")
const D = preload("res://scripts/daily.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(50.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_calendar()
	_boards()
	_marks()
	_week()
	_clearable()
	print("test_daily: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _calendar() -> void:
	expect(D.epoch_day(1970, 1, 1) == 0, "epoch day of 1970-01-01 is 0")
	expect(D.epoch_day(1970, 1, 2) == 1, "the day after the epoch is 1")
	expect(D.epoch_day(2000, 3, 1) - D.epoch_day(2000, 2, 28) == 2, "2000 is a leap year (divisible by 400)")
	expect(D.epoch_day(2028, 3, 1) - D.epoch_day(2028, 2, 28) == 2, "2028-02-29 exists")
	expect(D.epoch_day(2027, 3, 1) - D.epoch_day(2027, 2, 28) == 1, "2027 is not a leap year")
	expect(D.epoch_day(2027, 1, 1) - D.epoch_day(2026, 12, 31) == 1, "year end rolls into the next year")
	expect(D.epoch_day(2026, 12, 1) - D.epoch_day(2026, 11, 30) == 1, "month end rolls into the next month")
	expect(D.epoch_day(2026, 12, 31) - D.epoch_day(2026, 12, 1) == 30, "December has 31 days")
	expect(D.day_index(2026, 12, 1) == 0, "START is day index 0")
	expect(D.day_index(2026, 11, 30) == -1, "the day before START is -1")
	expect(D.day_index(2026, 12, 31) == 30, "day index counts calendar days")
	expect(D.day_index(2028, 2, 29) - D.day_index(2028, 2, 28) == 1, "leap day has its own index")
	expect(D.day_index(2026, 12, 25) == D.day_index(2026, 12, 25), "the same date gives the same index")


func _boards() -> void:
	expect(D.board_for(0) == D.FIRST, "day 0 is the first daily board")
	expect(D.board_for(D.day_index(2026, 12, 25)) == D.board_for(D.day_index(2026, 12, 25)), "the same date gives the same board")
	expect(D.board_for(-1) == D.board_for(D.SPAN - 1), "index -1 wraps to the same board as SPAN - 1")
	expect(D.is_daily_number(D.board_for(-1)), "negative indexes give daily boards")
	expect(D.board_for(-5000) >= D.FIRST and D.board_for(-5000) < D.FIRST + D.SPAN, "very negative indexes stay in range")
	var seen := {}
	var all_in_range := true
	for i in range(D.SPAN):
		var b := D.board_for(i)
		seen[b] = true
		all_in_range = all_in_range and D.is_daily_number(b)
	expect(seen.size() == D.SPAN, "2999 consecutive days give 2999 different boards")
	expect(all_in_range, "every daily board is inside the daily range")
	expect(D.is_daily_number(D.FIRST) and D.is_daily_number(D.FIRST + D.SPAN - 1), "range ends are daily")
	expect(not D.is_daily_number(D.FIRST - 1) and not D.is_daily_number(D.FIRST + D.SPAN), "boards outside the range are not daily")
	expect(D.FIRST + D.SPAN - 1 == 11999 and 11999 < R.MAX_BOARD, "the largest daily board fits under R.MAX_BOARD")
	expect(D.board_for(D.SPAN) == D.board_for(0), "the walk repeats after SPAN days")


func _marks() -> void:
	var a := [1, 3]
	var b: Array = D.mark(a, 2)
	expect(a == [1, 3], "mark does not change its input")
	expect(b == [1, 2, 3], "mark adds the day and keeps the list sorted")
	expect(D.mark([5, 1], 3) == [1, 3, 5], "mark sorts unsorted input")
	expect(D.mark([1, 2], 2) == [1, 2], "mark does not duplicate a day")
	expect(D.mark([], 7) == [7], "mark on an empty list")
	var big: Array = []
	for i in range(D.KEEP + 10):
		big.append(i)
	var kept: Array = D.mark(big, D.KEEP + 50)
	expect(kept.size() == D.KEEP, "mark keeps only KEEP days")
	expect(kept.back() == D.KEEP + 50, "the newest day is kept")
	expect(kept.front() == 11, "the oldest days are dropped first")
	expect(big.size() == D.KEEP + 10, "the bounded mark leaves the input unchanged")


func _week() -> void:
	var w: Array = D.week([94, 99], 100)
	expect(w.size() == 7, "week has seven days")
	expect(w == [true, false, false, false, false, true, false], "week is oldest first and ends today")
	expect(D.week([], 100) == [false, false, false, false, false, false, false], "an empty week is all false")
	expect(D.week([101], 100).all(func(v: bool) -> bool: return not v), "tomorrow does not count in this week")


func _clearable() -> void:
	var bad: Array = []
	for i in range(150):
		var board := D.board_for(i)
		var ok: bool = R.solve(R.deal(board)["cells"], R.WITNESS_ADDS, "top")["ok"]
		if not ok:
			bad.append(board)
	expect(bad.is_empty(), "first 150 daily boards are clearable; bad: %s" % str(bad))
