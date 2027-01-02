extends SceneTree
# Play state: selecting, entering and clearing digits, undo and restart, mistake marks, the hint
# (always the unique answer), completion and restoring saved digits. Boards come from the seeded generator.

const Generator := preload("res://scripts/suguru/generator.gd")
const Grid := preload("res://scripts/suguru/grid.gd")
const PlayState := preload("res://scripts/play/play_state.gd")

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
	var board := Generator.generate(5, 5, 7, 11)
	_check(not board.is_empty(), "generator returns a 5x5 board for seed 7")
	if board.is_empty():
		_finish()
		return
	_test_selection_and_entry(board)
	_test_givens_are_fixed(board)
	_test_mistake_marks(board)
	_test_undo_and_restart(board)
	_test_hint_follows_answer(board)
	_test_hint_refuses_with_marks(board)
	_test_hint_avoids_clashes(board)
	_test_oversized_digit_is_marked(board)
	_test_solved_detection(board)
	_test_restore_recovers(board)
	_finish()


# A legal but wrong digit is accepted without a mark. The next hint must not name a square whose answer
# digit clashes with the board, whenever some empty square has a clash-free answer digit.
func _test_hint_avoids_clashes(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var w := int(board["w"])
	var h := int(board["h"])
	var wrong_cell := -1
	var wrong_digit := 0
	for i in range(state.cell_count()):
		if state.is_given(i):
			continue
		for d in range(1, state.region_size(i) + 1):
			if d != int(board["solution"][i]) and not Grid.conflicts(w, h, board["regions"], state.values, i, d):
				wrong_cell = i
				wrong_digit = d
				break
		if wrong_cell >= 0:
			break
	_check(wrong_cell >= 0, "the board has a legal wrong digit to test with")
	if wrong_cell < 0:
		return
	state.select(wrong_cell)
	state.enter_digit(wrong_digit)
	_check(state.errors().is_empty(), "a legal wrong digit raises no mark")
	var hint := state.hint()
	_check(hint["ok"] == true, "a hint is still offered after a wrong digit")
	if not hint["ok"]:
		return
	var any_clash_free := false
	for i in range(state.cell_count()):
		if int(state.values[i]) == 0 and not Grid.conflicts(w, h, board["regions"], state.values, i, int(board["solution"][i])):
			any_clash_free = true
	if any_clash_free:
		var cell := int(hint["cell"])
		_check(not Grid.conflicts(w, h, board["regions"], state.values, cell, int(hint["digit"])), "the hinted digit fits the board as it stands")


func _test_oversized_digit_is_marked(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var small := -1
	for i in range(state.cell_count()):
		if not state.is_given(i) and state.region_size(i) < PlayState.MAX_DIGIT:
			small = i
			break
	_check(small >= 0, "the board has an empty square in a region smaller than 5")
	if small < 0:
		return
	state.select(small)
	state.enter_digit(PlayState.MAX_DIGIT)
	_check(state.bad_cells().has(small), "a digit larger than its region is marked as a mistake")
	_check(state.errors().has(Grid.ERROR_OUT_OF_RANGE), "errors reports the digit out of range")


func _test_selection_and_entry(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var blank := _first_blank(state)
	_check(not state.select(-1), "selecting a negative index is refused")
	_check(not state.select(state.cell_count()), "selecting past the board is refused")
	var refused := state.enter_digit(1)
	_check(refused["ok"] == false and refused["reason"] == PlayState.REASON_NO_SELECTION, "entering with nothing selected is refused")
	_check(state.select(blank), "a blank square can be selected")
	var answer := int(board["solution"][blank])
	var entered := state.enter_digit(answer)
	_check(entered["ok"] == true and int(state.values[blank]) == answer, "the right digit is placed")
	var again := state.enter_digit(answer)
	_check(again["ok"] == true and again["cleared"] == true and int(state.values[blank]) == 0, "entering the same digit again clears the square")
	_check(state.enter_digit(0)["reason"] == PlayState.REASON_OUT_OF_RANGE, "digit 0 is out of range")
	_check(state.enter_digit(6)["reason"] == PlayState.REASON_OUT_OF_RANGE, "digit 6 is out of range on the pad")
	_check(state.clear_selected()["reason"] == PlayState.REASON_ALREADY_BLANK, "clearing an empty square is refused")
	state.enter_digit(answer)
	_check(state.clear_selected()["cleared"] == true and int(state.values[blank]) == 0, "clear empties a filled square")


func _test_givens_are_fixed(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var given := _first_given(state)
	_check(given >= 0, "the board has at least one given")
	if given < 0:
		return
	_check(state.select(given), "a given square can be selected to look at")
	var wrong := 1 + (int(board["solution"][given]) % 5)
	var result := state.enter_digit(wrong)
	_check(result["ok"] == false and result["reason"] == PlayState.REASON_GIVEN, "a given cannot be changed")
	_check(state.clear_selected()["reason"] == PlayState.REASON_GIVEN, "a given cannot be cleared")
	_check(int(state.values[given]) == int(board["givens"][given]), "the given keeps its value")


func _test_mistake_marks(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var blank := _first_blank(state)
	var answer := int(board["solution"][blank])
	var clash := _conflicting_digit(state, blank)
	_check(clash > 0, "a blank square with a rule-breaking digit exists in this board")
	if clash <= 0:
		return
	state.select(blank)
	state.enter_digit(clash)
	_check(state.bad_cells().has(blank), "a rule-breaking digit is marked as a mistake")
	_check(not state.errors().is_empty(), "errors lists the broken rule")
	state.clear_selected()
	_check(state.bad_cells().is_empty(), "clearing the mistake removes its mark")
	_check(answer != clash, "the wrong digit differs from the answer")


func _test_undo_and_restart(board: Dictionary) -> void:
	var state := PlayState.new(board)
	_check(not state.can_undo() and state.undo() == false, "nothing to undo at the start")
	_check(state.restart() == false, "restart on a fresh board changes nothing")
	var blank := _first_blank(state)
	state.select(blank)
	state.enter_digit(int(board["solution"][blank]))
	_check(state.can_undo() and state.undo() == true and int(state.values[blank]) == 0, "undo removes the last digit")
	state.select(blank)
	state.enter_digit(int(board["solution"][blank]))
	_check(state.restart() == true, "restart clears the player's digits")
	_check(state.values == state.givens_copy(), "after restart only the givens remain")
	_check(state.undo() == true and int(state.values[blank]) == int(board["solution"][blank]), "undo brings back the digits restart cleared")


func _test_hint_follows_answer(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var steps := 0
	while steps < 200:
		var hint := state.hint()
		if not hint["ok"]:
			break
		var cell := int(hint["cell"])
		var digit := int(hint["digit"])
		_check(digit == int(board["solution"][cell]), "hint digit matches the unique answer (step %d)" % steps)
		_check(String(hint["why"]).length() > 0, "hint has a why sentence (step %d)" % steps)
		_check(state.select(cell) and state.enter_digit(digit)["ok"] == true, "the hinted digit can be entered (step %d)" % steps)
		steps += 1
	_check(state.is_solved(), "following hints from a blank-ish board finishes it")
	_check(state.hint()["reason"] == PlayState.REASON_BOARD_FULL, "a finished board has nothing to hint")
	_check(state.errors().is_empty(), "a board solved by hints has no errors")


func _test_hint_refuses_with_marks(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var blank := _first_blank(state)
	var clash := _conflicting_digit(state, blank)
	if clash <= 0:
		_check(false, "a conflicting digit exists for the marks check")
		return
	state.select(blank)
	state.enter_digit(clash)
	var hint := state.hint()
	_check(hint["ok"] == false and hint["reason"] == PlayState.REASON_FIX_MARKS_FIRST, "hints wait until the marked squares are fixed")
	state.clear_selected()
	_check(state.hint()["ok"] == true, "hints return once the mark is cleared")


func _test_solved_detection(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var solved_values: Array = board["solution"].duplicate()
	state.values = solved_values
	_check(state.is_solved(), "the full answer counts as solved")
	var wrong := solved_values.duplicate()
	var cell := _first_blank_index(board)
	if cell >= 0:
		wrong[cell] = 0
		state.values = wrong
		_check(not state.is_solved(), "a board with a blank square is not solved")


func _test_restore_recovers(board: Dictionary) -> void:
	var state := PlayState.new(board)
	var blank := _first_blank(state)
	var saved := state.to_saved()
	saved[blank] = 3
	_check(state.restore(saved) == true and int(state.values[blank]) == 3, "saved digits come back")
	var damaged := saved.duplicate()
	damaged[blank] = "junk"
	state.restore(damaged)
	_check(int(state.values[blank]) == 0, "a damaged saved digit becomes blank")
	damaged[blank] = 99
	state.restore(damaged)
	_check(int(state.values[blank]) == 0, "an out-of-range saved digit becomes blank")
	var short: Array = saved.slice(0, saved.size() - 1)
	_check(state.restore(short) == false, "a saved list of the wrong size is refused")
	var given := _first_given(state)
	var overwritten := state.to_saved()
	overwritten[given] = 0
	state.restore(overwritten)
	_check(int(state.values[given]) == int(board["givens"][given]), "saved data cannot remove a given")


func _first_blank(state: PlayState) -> int:
	return _first_blank_index(state.puzzle)


func _first_blank_index(board: Dictionary) -> int:
	for i in range(int(board["w"]) * int(board["h"])):
		if int(board["givens"][i]) == 0:
			return i
	return -1


func _first_given(state: PlayState) -> int:
	for i in range(state.cell_count()):
		if state.is_given(i):
			return i
	return -1


# A digit that breaks a rule on this square, given the current digits, or 0 when none exists.
func _conflicting_digit(state: PlayState, i: int) -> int:
	for d in range(1, state.region_size(i) + 1):
		if Grid.conflicts(int(state.puzzle["w"]), int(state.puzzle["h"]), state.puzzle["regions"], state.values, i, d):
			return d
	return 0


func _finish() -> void:
	print("SUMMARY test_play_state: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures > 0 else 0)
