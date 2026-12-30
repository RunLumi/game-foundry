extends RefCounted
## Daily board: one board per calendar date, the same for every player. The board for a day
## is FIRST + (index * STEP) mod SPAN, where index counts days from START. SPAN is prime and
## STEP is not a multiple of it, so the walk visits all SPAN boards before any repeats. No
## streaks: a missed day costs nothing, and cleared days are only remembered for the week row.
## Pure helpers, no scene or save state.

const START := [2026, 12, 1]  ## day index 0
const FIRST := 9001  ## first daily board number
const SPAN := 2999  ## prime: the walk visits every board before repeating
const STEP := 1009  ## not a multiple of SPAN, so consecutive days land far apart
const KEEP := 400  ## days of cleared dailies kept in the save


## Days since 1970-01-01 for a date (calendar date only; time and zone are ignored).
static func epoch_day(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": 12, "minute": 0, "second": 0}) / 86400)


## Days since START for a calendar date; START itself is 0 and earlier dates are negative.
static func day_index(year: int, month: int, day: int) -> int:
	var s: Array = START
	return epoch_day(year, month, day) - epoch_day(s[0], s[1], s[2])


## The daily board number for a day index. Negative indexes wrap like any other.
static func board_for(index: int) -> int:
	return FIRST + posmod(index * STEP, SPAN)


## True for any board number a daily can produce: FIRST up to FIRST + SPAN - 1.
static func is_daily_number(board: int) -> bool:
	return board >= FIRST and board < FIRST + SPAN


## Adds a day to the cleared list, keeping it sorted, unique and bounded to KEEP newest.
## The input array is never changed.
static func mark(cleared: Array, index: int) -> Array:
	var out := cleared.duplicate()
	if not out.has(index):
		out.append(index)
	out.sort()
	return out.slice(maxi(0, out.size() - KEEP))


## Cleared days among the seven ending today (oldest first): for the calm week row.
static func week(cleared: Array, today: int) -> Array:
	var out: Array = []
	for d in range(today - 6, today + 1):
		out.append(cleared.has(d))
	return out
