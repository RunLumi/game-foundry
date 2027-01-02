extends RefCounted
# Play state for one Region Digits board. Pure logic: no scene, no I/O, no randomness.
# The player's digits live in `values`; givens never change. Every change can be undone.
# Rules come from scripts/suguru/grid.gd, so the screen and the tests judge a move the same way.

const Grid := preload("res://scripts/suguru/grid.gd")

const MAX_DIGIT := 5
const NO_CELL := -1
const HISTORY_LIMIT := 200

const REASON_NO_SELECTION := "no_selection"
const REASON_GIVEN := "given"
const REASON_OUT_OF_RANGE := "out_of_range"
const REASON_ALREADY_BLANK := "already_blank"
const REASON_FIX_MARKS_FIRST := "fix_marks_first"
const REASON_BOARD_FULL := "board_full"

const WHY_FORCED := "Only %d fits this square: every other digit repeats in its region or touches an equal digit."
const WHY_ANSWER := "The only complete answer has %d in this square."

var puzzle: Dictionary = {}
var values: Array = []
var selected: int = NO_CELL
var last_hint: Dictionary = {}

var _region_sizes: Dictionary = {}
var _history: Array = []


func _init(board: Dictionary = {}) -> void:
	puzzle = board
	values = givens_copy()
	if not puzzle.is_empty():
		_region_sizes = Grid.region_sizes(puzzle["regions"])


func cell_count() -> int:
	return int(puzzle.get("w", 0)) * int(puzzle.get("h", 0))


func givens_copy() -> Array:
	var out: Array = []
	for g in puzzle.get("givens", []):
		out.append(int(g))
	return out


func is_given(i: int) -> bool:
	return int(puzzle["givens"][i]) != 0


# Number of cells in the region that holds cell i; its digits run from 1 to this size.
func region_size(i: int) -> int:
	return int(_region_sizes[puzzle["regions"][i]])


func select(i: int) -> bool:
	if i < 0 or i >= cell_count():
		return false
	selected = i
	return true


func deselect() -> void:
	selected = NO_CELL


# Puts a digit in the selected square. Entering the digit that is already there clears the square.
# Returns {"ok": bool, "reason": String, "cleared": bool}. A wrong digit is accepted and marked.
func enter_digit(digit: int) -> Dictionary:
	var refusal := _check_editable()
	if not refusal.is_empty():
		return refusal
	if digit < 1 or digit > MAX_DIGIT:
		return _refuse(REASON_OUT_OF_RANGE)
	var cleared := int(values[selected]) == digit
	_commit(selected, 0 if cleared else digit)
	return {"ok": true, "reason": "", "cleared": cleared}


func clear_selected() -> Dictionary:
	var refusal := _check_editable()
	if not refusal.is_empty():
		return refusal
	if int(values[selected]) == 0:
		return _refuse(REASON_ALREADY_BLANK)
	_commit(selected, 0)
	return {"ok": true, "reason": "", "cleared": true}


func can_undo() -> bool:
	return not _history.is_empty()


func undo() -> bool:
	if _history.is_empty():
		return false
	values = _history.pop_back()
	last_hint = {}
	return true


# Puts every player digit back to blank. Undo brings the digits back.
func restart() -> bool:
	var fresh := givens_copy()
	if fresh == values:
		return false
	_push_history()
	values = fresh
	last_hint = {}
	return true


# Every rule the current digits break (see Grid.check_values). Empty when nothing is broken.
func errors() -> Array:
	return Grid.check_values(puzzle, values)


# Indexes of the squares whose digit breaks a rule: the mistake marks on the board.
func bad_cells() -> Array:
	var out: Array = []
	var w := int(puzzle["w"])
	var h := int(puzzle["h"])
	for i in range(cell_count()):
		var v := int(values[i])
		if v == 0:
			continue
		if v > region_size(i) or Grid.conflicts(w, h, puzzle["regions"], values, i, v):
			out.append(i)
	return out


func is_solved() -> bool:
	return Grid.is_complete(puzzle, values)


func blank_count() -> int:
	var n := 0
	for v in values:
		if int(v) == 0:
			n += 1
	return n


# The next help move. It selects a square and names its digit. It always matches the unique answer.
# A square is preferred when the digits already on the board leave it exactly one legal digit, and
# the "why" sentence says so. Otherwise the answer's digit is given for the first empty square.
# Returns {"ok": bool, "reason": String} when there is no hint, otherwise
# {"ok": true, "kind": "forced" | "answer", "cell": int, "digit": int, "why": String}.
func hint() -> Dictionary:
	if not errors().is_empty():
		return {"ok": false, "reason": REASON_FIX_MARKS_FIRST}
	var w := int(puzzle["w"])
	var h := int(puzzle["h"])
	var solution: Array = puzzle["solution"]
	for i in range(cell_count()):
		if int(values[i]) != 0:
			continue
		var options := _legal_digits(i, w, h)
		if options.size() == 1 and int(options[0]) == int(solution[i]):
			last_hint = _hint_result("forced", i, int(solution[i]), WHY_FORCED % int(solution[i]))
			selected = i
			return last_hint
	# No square is forced: give the answer's digit for the first empty square whose digit does not clash
	# with what is already on the board, or for the first empty square when every one clashes.
	var pick := -1
	for i in range(cell_count()):
		if int(values[i]) != 0:
			continue
		if pick < 0:
			pick = i
		if not Grid.conflicts(w, h, puzzle["regions"], values, i, int(solution[i])):
			pick = i
			break
	if pick < 0:
		return {"ok": false, "reason": REASON_BOARD_FULL}
	last_hint = _hint_result("answer", pick, int(solution[pick]), WHY_ANSWER % int(solution[pick]))
	selected = pick
	return last_hint


# Saved form of the player's digits. Givens are not saved: they come from the board.
func to_saved() -> Array:
	return values.duplicate()


# Loads saved digits. Anything malformed becomes blank, and givens always come from the board.
# Returns false when the saved list does not match this board's size (nothing is changed then).
func restore(saved: Array) -> bool:
	if saved.size() != cell_count():
		return false
	var fresh := givens_copy()
	for i in range(saved.size()):
		if is_given(i):
			continue
		var raw = saved[i]
		var v := 0
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			v = int(raw)
		if v >= 1 and v <= MAX_DIGIT:
			fresh[i] = v
	values = fresh
	_history.clear()
	last_hint = {}
	return true


func _check_editable() -> Dictionary:
	if selected == NO_CELL:
		return _refuse(REASON_NO_SELECTION)
	if is_given(selected):
		return _refuse(REASON_GIVEN)
	return {}


func _refuse(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "cleared": false}


func _commit(i: int, v: int) -> void:
	_push_history()
	values[i] = v
	last_hint = {}


func _push_history() -> void:
	_history.append(values.duplicate())
	if _history.size() > HISTORY_LIMIT:
		_history.pop_front()


func _legal_digits(i: int, w: int, h: int) -> Array:
	var out: Array = []
	for d in range(1, region_size(i) + 1):
		if not Grid.conflicts(w, h, puzzle["regions"], values, i, d):
			out.append(d)
	return out


func _hint_result(kind: String, cell: int, digit: int, why: String) -> Dictionary:
	return {"ok": true, "kind": kind, "cell": cell, "digit": digit, "why": why}
