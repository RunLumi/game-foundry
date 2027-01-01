extends RefCounted
## All papers. A paper's name (id) is what the save file keeps:
##   "12"         a 5 x 5 paper of version 1.0 (old_papers.gd), English words
##   "en:7:12"    the 13th paper of the 7 x 7 book of a set; sets are "num" (numbers) and languages of words
##   "en:d:12"    the daily paper of the 13th day since Monday 28 December 2026
## content/<set>.json is made by tools/levelgen/fill_in_papers.py, which also checks that each has one answer.

const Rules = preload("res://scripts/rules.gd")
const Old = preload("res://scripts/old_papers.gd")

## Sets and what they are called: every language by its own name.
const SETS := [["num", ""], ["en", "English"], ["es", "Español"], ["fr", "Français"], ["de", "Deutsch"], ["it", "Italiano"], ["pt", "Português"]]
const SIZES := [5, 7, 9, 11]
const WEEK := [7, 7, 9, 9, 9, 11, 11]  # Monday first
const OLD_BOOK := 70  # the first daily paper of 1.0
const OLD_DAYS := 27  # its days up to 27 December 2026; the later ones became papers of the English 5 x 5 book
const FIRST_DAY := 1798416000  # 28 December 2026, as Unix time of that date
const OLD_FIRST_DAY := 1796083200  # 1 December 2026
const DAY := 86400

static var _sets := {}


static func is_set(s: Variant) -> bool:
	return s is String and SETS.any(func(x: Array) -> bool: return x[0] == s)


static func content(s: String) -> Dictionary:
	if not _sets.has(s):
		_sets[s] = JSON.parse_string(FileAccess.get_file_as_string("res://content/%s.json" % s))
	return _sets[s]


static func count(s: String, size: int) -> int:
	return content(s)["books"][str(size)].size() + (Old.PAPERS.size() - OLD_DAYS if s == "en" and size == 5 else 0)


## The names of a book's papers in order.
static func book(s: String, size: int) -> Array:
	var out: Array = range(content(s)["books"][str(size)].size()).map(func(i: int) -> String: return "%s:%d:%d" % [s, size, i])
	if s == "en" and size == 5:
		for i in Old.PAPERS.size():
			if i < OLD_BOOK or i >= OLD_BOOK + OLD_DAYS:
				out.append(str(i))
	return out


## What a name says: {set, size, n (the number shown, from 1), day (Unix time of a daily paper, or 0)}. {} when it names nothing.
static func about(id: Variant) -> Dictionary:
	if not id is String:
		return {}
	if id.is_valid_int() and str(int(id)) == id:
		var i := int(id)
		if i < 0 or i >= Old.PAPERS.size():
			return {}
		if i >= OLD_BOOK and i < OLD_BOOK + OLD_DAYS:
			return {"set": "en", "size": 5, "n": i + 1, "day": OLD_FIRST_DAY + (i - OLD_BOOK) * DAY}
		return {"set": "en", "size": 5, "n": content("en")["books"]["5"].size() + i + 1 - (OLD_DAYS if i >= OLD_BOOK else 0), "day": 0}
	var part: PackedStringArray = id.split(":")
	if part.size() != 3 or not is_set(part[0]) or not part[2].is_valid_int() or str(int(part[2])) != part[2]:
		return {}
	var k := int(part[2])
	if part[1] == "d":
		return {} if k < 0 or k > 36500 else {"set": part[0], "size": WEEK[k % 7], "n": k + 1, "day": FIRST_DAY + k * DAY}
	if not part[1] in ["5", "7", "9", "11"]:
		return {}
	var size := int(part[1])
	if k < 0 or k >= content(part[0])["books"][part[1]].size():
		return {}
	return {"set": part[0], "size": size, "n": k + 1, "day": 0}


static func open(id: String) -> Dictionary:
	var a := about(id)
	if id.is_valid_int():
		var old: Array = Old.PAPERS[int(id)]
		return Rules.make(id, 5, old[0], Array(old[1].split(" ")), -1, Array(old[2].split("")).map(func(c: String) -> int: return c.unicode_at(0) - 97))
	var part := id.split(":")
	var days: Array = content(part[0])["days"]
	var raw: Array = days[int(part[2]) % days.size()] if part[1] == "d" else content(part[0])["books"][part[1]][int(part[2])]
	var n: int = a["size"]
	var slots := Rules.slots_of(raw[0], n)
	var words := slots.map(func(s: Array) -> String: return Rules.read_slot(raw[0], s))
	words.sort_custom(func(x: String, y: String) -> bool: return x < y if x.length() == y.length() else x.length() < y.length())
	return Rules.make(id, n, raw[0], words, int(raw[1]), [])


static func is_numbers(id: String) -> bool:
	return id.begins_with("num:")


# ── days ────────────────────────────────────────────────────────────────────
## Today by the player's calendar, as the Unix time of that date.
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]}))


## The paper of a day: "" before there was one. Until 27 December 2026 the days are those of version 1.0.
static func of_day(s: String, day: int) -> String:
	if day >= FIRST_DAY:
		return "%s:d:%d" % [s, (day - FIRST_DAY) / DAY]
	if s == "en" and day >= OLD_FIRST_DAY:
		return str(OLD_BOOK + (day - OLD_FIRST_DAY) / DAY)
	return ""


## The papers of the last days, today first.
static func recent(s: String, now: int, most: int) -> Array:
	var out: Array = []
	for k in most:
		var id := of_day(s, now - k * DAY)
		if id == "":
			break
		out.append(id)
	return out
