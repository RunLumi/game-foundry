extends RefCounted
## The one file this game keeps: user://table.json. It is written beside itself and renamed,
## so a kill during a write leaves the old file. Reading never trusts it: a damaged or edited
## file reads as nothing here, and scripts/game.gd checks every field it takes.

const PATH := "user://table.json"
const MOST_BYTES := 200000


static func write(data: Dictionary) -> bool:
	var tmp := PATH + ".new"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("The table could not be saved: %s" % FileAccess.get_open_error())
		return false
	var text := JSON.stringify(data)
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(tmp) != text:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(PATH)) == OK


static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() > MOST_BYTES:
		return {}
	var bytes := file.get_buffer(file.get_length())
	# Only plain ASCII JSON is ever written; anything else is damage.
	for b in bytes:
		if b == 0 or b >= 128:
			return {}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


static func clear() -> void:
	for path in [PATH, PATH + ".new"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A whole number from a JSON value, or `otherwise` when it is not one in [low, high].
static func whole(v: Variant, low: int, high: int, otherwise: int) -> int:
	if typeof(v) == TYPE_INT and v >= low and v <= high:
		return v
	if typeof(v) == TYPE_FLOAT and is_finite(v) and v == floorf(v) and v >= low and v <= high:
		return int(v)
	return otherwise


## A list of whole numbers in [low, high], or null when anything in it is not one.
static func whole_list(v: Variant, low: int, high: int, most: int) -> Variant:
	if typeof(v) != TYPE_ARRAY or (v as Array).size() > most:
		return null
	var out: Array = []
	for item in v:
		var n := whole(item, low, high, low - 1)
		if n < low:
			return null
		out.append(n)
	return out
