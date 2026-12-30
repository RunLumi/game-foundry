extends RefCounted
## Dice of the day: one seed for each calendar date, the same for every player. No streaks: a
## missed day costs nothing. Pure helpers, no scene or save state.

const Fate = preload("res://scripts/fate.gd")

const START := [2026, 12, 1]  # day index 0
const KEEP := 400  # days kept in the save
const SALT := 0x59A72


## Days since START for a calendar date.
static func day_index(year: int, month: int, day: int) -> int:
	return _epoch_day(year, month, day) - _epoch_day(START[0], START[1], START[2])


## The device's own calendar day, as an index.
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return maxi(0, day_index(int(d["year"]), int(d["month"]), int(d["day"])))


static func _epoch_day(year: int, month: int, day: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": 12, "minute": 0, "second": 0}) / 86400)


static func seed_for(index: int) -> int:
	return maxi(1, Fate.mix(SALT + index * 7919) & Fate.SEED_MAX)


## Adds a day to the list, sorted, once, at most KEEP. The input is never changed.
static func mark(done: Array, index: int) -> Array:
	var out := done.duplicate()
	if not out.has(index):
		out.append(index)
	out.sort()
	return out.slice(maxi(0, out.size() - KEEP))


## The seven days ending today, oldest first: true where the day's dice were played.
static func week(done: Array, today: int) -> Array:
	var out: Array = []
	for d in range(today - 6, today + 1):
		out.append(done.has(d))
	return out
