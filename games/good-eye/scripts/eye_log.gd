extends RefCounted
## Per-player record of first cuts: how far each cut sat from an even split and which piece was larger.
## Pure data handling. Stored as user://eye_log.json through the verified safe writer; damage reads as empty.

const Geometry = preload("res://scripts/split_geometry.gd")
const SafeFile = preload("res://scripts/safe_file.gd")

const PATH := "user://eye_log.json"
const MAX_KEPT := 200
const MIN_FOR_LEAN := 10
const WINDOW := 20
const LEAN_FLOOR := 0.5
const FORMAT_VERSION := 1
const MAX_POINTS := 50.0


## One cut as a record: e is the error in points, a is the axis, s is the signed lean in points.
static func entry(key: String, percent_a: float, angle_degrees: float) -> Dictionary:
	var names: Array[String] = Geometry.side_names(angle_degrees)
	var a_side: String = names[0]
	var axis: String = "flat" if a_side == "lower" or a_side == "upper" else "steep"
	var larger_side: String = "lower" if axis == "flat" else "right"
	var signed: float = (percent_a - 50.0) if a_side == larger_side else (50.0 - percent_a)
	return {"k": key, "e": absf(50.0 - percent_a), "a": axis, "s": signed}


static func _is_number(value: Variant) -> bool:
	var kind: int = typeof(value)
	return (kind == TYPE_FLOAT or kind == TYPE_INT) and is_finite(float(value))


## Returns a fresh, validated copy of the record, or an empty dictionary when it is not valid.
static func _clean(item: Variant) -> Dictionary:
	if typeof(item) != TYPE_DICTIONARY:
		return {}
	var source: Dictionary = item
	var key: Variant = source.get("k")
	var error: Variant = source.get("e")
	var axis: Variant = source.get("a")
	var signed: Variant = source.get("s")
	if typeof(key) != TYPE_STRING or typeof(axis) != TYPE_STRING:
		return {}
	if not _is_number(error) or not _is_number(signed):
		return {}
	if axis != "flat" and axis != "steep":
		return {}
	var error_value: float = float(error)
	var signed_value: float = float(signed)
	if error_value < 0.0 or error_value > MAX_POINTS or absf(signed_value) > MAX_POINTS:
		return {}
	return {"k": String(key), "e": error_value, "a": String(axis), "s": signed_value}


static func read() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return []
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return []
	var raw: Variant = (data as Dictionary).get("cuts")
	if typeof(raw) != TYPE_ARRAY:
		return []
	var cuts: Array = []
	for item in raw:
		var clean: Dictionary = _clean(item)
		if not clean.is_empty():
			cuts.append(clean)
	return cuts


## Appends the cut and saves, unless a cut with the same key already exists. Returns true when added.
static func add(new_entry: Dictionary) -> bool:
	var clean: Dictionary = _clean(new_entry)
	if clean.is_empty():
		return false
	var cuts: Array = read()
	for existing in cuts:
		if (existing as Dictionary)["k"] == clean["k"]:
			return false
	cuts.append(clean)
	while cuts.size() > MAX_KEPT:
		cuts.pop_front()
	var text: String = JSON.stringify({"version": FORMAT_VERSION, "cuts": cuts})
	return SafeFile.write_text(PATH, text)


static func recent(cuts: Array, count: int = WINDOW) -> Array:
	var start: int = maxi(0, cuts.size() - maxi(count, 0))
	return cuts.slice(start)


static func average_error(cuts: Array) -> float:
	if cuts.is_empty():
		return -1.0
	var total: float = 0.0
	for cut in cuts:
		total += float((cut as Dictionary)["e"])
	return total / float(cuts.size())


static func best_error(cuts: Array) -> float:
	if cuts.is_empty():
		return -1.0
	var best: float = INF
	for cut in cuts:
		best = minf(best, float((cut as Dictionary)["e"]))
	return best


## Mean signed lean of the newest WINDOW cuts on this axis; 0.0 when too few cuts or the lean is slight.
static func lean(cuts: Array, axis: String) -> float:
	var same_axis: Array = []
	for cut in cuts:
		if (cut as Dictionary)["a"] == axis:
			same_axis.append(cut)
	if same_axis.size() < MIN_FOR_LEAN:
		return 0.0
	var window: Array = recent(same_axis, WINDOW)
	var total: float = 0.0
	for cut in window:
		total += float((cut as Dictionary)["s"])
	var mean: float = total / float(window.size())
	if absf(mean) < LEAN_FLOOR:
		return 0.0
	return mean


## [average error of the first 20 cuts, average error of the latest 20] once there are at least 40 cuts.
static func progress(cuts: Array) -> Array:
	if cuts.size() < 2 * WINDOW:
		return []
	var first: float = average_error(cuts.slice(0, WINDOW))
	var latest: float = average_error(recent(cuts, WINDOW))
	return [first, latest]


static func clear_all() -> void:
	for path in [PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
