extends RefCounted
## The tiles: which are done, the squares of those that were begun, and the date that was open when the app
## was left. The days in a row are kept in daily.gd, as in version 1.0. That version had other boards for its
## days, so a day solved there is no tile that is done here.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const PATH := "user://days.json"
const MOST_KEPT := 400


static func load_saved() -> Dictionary:
	var out := {"open": "", "kept": {}, "done": []}
	if not FileAccess.file_exists(PATH):
		return out
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return out
	var raw: Dictionary = json.data
	if raw.get("open") is String and is_date(raw["open"]):
		out["open"] = raw["open"]
	if raw.get("done") is Array:
		for date in raw["done"]:
			if date is String and is_date(date) and not date in out["done"]:
				out["done"].append(date)
	if raw.get("kept") is Dictionary:
		for key in raw["kept"]:
			if is_date(str(key)):
				var marks := Rules.checked(Boards.make(Boards.day_index(str(key))), raw["kept"][key])
				if not marks.is_empty():
					out["kept"][str(key)] = marks
	return out


static func save(days: Dictionary) -> bool:
	var kept := {}
	var dates: Array = days["kept"].keys()
	dates.sort()
	for key in dates.slice(-MOST_KEPT) + ([days["open"]] if days["kept"].has(days["open"]) else []):
		kept[key] = Rules.packed(days["kept"][key])
	return SafeFile.write_text(PATH, JSON.stringify({"open": days["open"], "kept": kept, "done": days["done"]}))


## The squares a tile opens with: what was begun, the whole picture when it is done, or nothing.
static func squares_of(days: Dictionary, date_key: String) -> Array:
	var board := Boards.make(Boards.day_index(date_key))
	return days["kept"].get(date_key, board["answer"].duplicate() if date_key in days["done"] else Rules.blank(board))


static func is_date(text: String) -> bool:
	return Daily._valid_date(text) and text.length() == 10 and shifted(text, 0) == text


## The date some days before or after another.
static func shifted(date_key: String, by: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(date_key + "T12:00:00")) + by * 86400)


## Monday 0 to Sunday 6.
static func weekday(date_key: String) -> int:
	return posmod(int(floor(Time.get_unix_time_from_datetime_string(date_key + "T12:00:00") / 86400.0)) + 3, 7)
