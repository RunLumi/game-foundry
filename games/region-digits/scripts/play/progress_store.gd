extends RefCounted
# Saved progress in user://, one JSON file written through a temporary file. Progress is the board the
# player is on and each board's digits. A file that cannot be read or has the wrong shape is kept
# aside as a .bad copy and the player starts fresh: a damaged save never stops the game.

const PATH := "user://region_digits_progress.json"
const VERSION := 1


static func fresh() -> Dictionary:
	return {"version": VERSION, "current": 0, "boards": {}}


static func load_progress(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fresh()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or not _is_number(parsed.get("version", null)) or int(parsed["version"]) != VERSION:
		_set_aside(path)
		return fresh()
	return _sanitize(parsed)


# Writes the new file beside the old one, then replaces the old one. If the write fails, the old file stays.
static func save_progress(data: Dictionary, path: String = PATH) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(JSON.stringify(_sanitize(data)))
	file.close()
	if not wrote:
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, path) == OK:
		return true
	# Some platforms refuse to rename over an existing file: remove the old copy and try once more.
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


static func _sanitize(data: Dictionary) -> Dictionary:
	var clean := fresh()
	var current = data.get("current", 0)
	if _is_number(current):
		clean["current"] = maxi(int(current), 0)
	var boards = data.get("boards", {})
	if typeof(boards) != TYPE_DICTIONARY:
		return clean
	for id in boards:
		var entry = boards[id]
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("values", null)) != TYPE_ARRAY:
			continue
		var digits: Array = []
		for v in entry["values"]:
			digits.append(int(v) if _is_number(v) else 0)
		var flag = entry.get("solved", false)
		clean["boards"][str(id)] = {"values": digits, "solved": typeof(flag) == TYPE_BOOL and flag}
	return clean


static func _is_number(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _set_aside(path: String) -> void:
	var bad := path + ".bad"
	if FileAccess.file_exists(bad):
		DirAccess.remove_absolute(bad)
	DirAccess.rename_absolute(path, bad)
