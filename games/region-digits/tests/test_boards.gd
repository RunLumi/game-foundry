extends SceneTree
# Every shipped board (data/boards.json) is valid: sizes, connected regions of 1 to 5 cells, a complete
# answer that breaks no rule, givens that agree with it, unique ids, and exactly one solution.

const BoardLibrary := preload("res://scripts/play/board_library.gd")
const Grid := preload("res://scripts/suguru/grid.gd")
const Solver := preload("res://scripts/suguru/solver.gd")

const MIN_BOARDS := 24

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var text := FileAccess.get_file_as_string("res://data/boards.json")
	_check(not text.is_empty(), "data/boards.json exists")
	var boards := BoardLibrary.load_boards()
	_check(boards.size() >= MIN_BOARDS, "at least %d boards load (got %d)" % [MIN_BOARDS, boards.size()])
	_check(boards.size() == _raw_count(), "every raw entry is a valid board (no entry was skipped)")
	var ids := {}
	for board in boards:
		var id := str(board["id"])
		_check(not ids.has(id), "board id %s is unique" % id)
		ids[id] = true
		_check_board(board, id)
	print("SUMMARY test_boards: %d/%d checks passed, %d boards" % [_checks - _failures, _checks, boards.size()])
	quit(1 if _failures > 0 else 0)


func _check_board(board: Dictionary, id: String) -> void:
	var w := int(board["w"])
	var h := int(board["h"])
	_check((w == 5 and h == 5) or (w == 6 and h == 6), "%s is 5x5 or 6x6" % id)
	_check(_regions_valid(board), "%s has connected regions of 1 to 5 cells" % id)
	var solution: Array = board["solution"]
	_check(Grid.is_complete(board, solution), "%s: the answer is complete and breaks no rule" % id)
	var givens_agree := true
	for i in range(w * h):
		if int(board["givens"][i]) != 0 and int(board["givens"][i]) != int(solution[i]):
			givens_agree = false
	_check(givens_agree, "%s: every given matches the answer" % id)
	var count := int(Solver.count_solutions(board, 2)["count"])
	_check(count == 1, "%s has exactly one solution (solver found %d)" % [id, count])


func _regions_valid(board: Dictionary) -> bool:
	var w := int(board["w"])
	var h := int(board["h"])
	var regions: Array = board["regions"]
	var sizes := Grid.region_sizes(regions)
	for r in sizes.keys():
		if int(sizes[r]) < 1 or int(sizes[r]) > 5:
			return false
	for r in sizes.keys():
		var cells: Array = []
		for i in range(w * h):
			if regions[i] == r:
				cells.append(i)
		if not _connected(cells, w):
			return false
	return true


func _connected(cells: Array, w: int) -> bool:
	if cells.is_empty():
		return false
	var seen := {cells[0]: true}
	var stack := [cells[0]]
	while not stack.is_empty():
		var i: int = stack.pop_back()
		for j in cells:
			if seen.has(j):
				continue
			var dx := absi(int(j) % w - int(i) % w)
			var dy := absi(int(j) / w - int(i) / w)
			if dx + dy == 1:
				seen[j] = true
				stack.append(j)
	return seen.size() == cells.size()


func _raw_count() -> int:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/boards.json"))
	if typeof(parsed) != TYPE_DICTIONARY:
		return -1
	return (parsed.get("boards", []) as Array).size()
