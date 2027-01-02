extends RefCounted
# Reads the pre-verified boards shipped in data/boards.json. Each board was generated from a seed and
# checked offline: one complete answer, and the givens agree with it (tests/test_boards.gd checks every
# board again with the solver). Pure data reading; a malformed entry is skipped, never shown half-built.

const PATH := "res://data/boards.json"
const SUPPORTED_VERSION := 1


static func load_boards(path: String = PATH) -> Array:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return []
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != SUPPORTED_VERSION:
		return []
	var out: Array = []
	for raw in parsed.get("boards", []):
		var board := to_board(raw)
		if not board.is_empty():
			out.append(board)
	return out


# Converts one raw entry (parsed JSON) to a board dictionary, or {} when its sizes do not fit.
static func to_board(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var w := int(raw.get("w", 0))
	var h := int(raw.get("h", 0))
	var n := w * h
	if w < 2 or h < 2:
		return {}
	var board := {
		"id": str(raw.get("id", "")),
		"w": w,
		"h": h,
		"regions": _ints(raw.get("regions", [])),
		"givens": _ints(raw.get("givens", [])),
		"solution": _ints(raw.get("solution", [])),
	}
	if board["id"] == "":
		return {}
	for key in ["regions", "givens", "solution"]:
		if board[key].size() != n:
			return {}
	return board


static func _ints(items) -> Array:
	var out: Array = []
	if typeof(items) != TYPE_ARRAY:
		return out
	for item in items:
		out.append(int(item))
	return out
