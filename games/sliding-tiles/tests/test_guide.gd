extends SceneTree
## Checks scripts/guide.gd: stages cover the board, every route places its stage and keeps earlier
## stages, play ends in time, 3x3 routes are shortest, and the longest route call per size is timed.

const Guide = preload("res://scripts/guide.gd")
const Rules = preload("res://scripts/rules.gd")
const CLASSICS_PATH := "res://scripts/classics.gd"
const SHUFFLES := [[3, 60], [4, 40], [5, 15], [6, 6]]
const MAX_ROUNDS := 60
const MAX_MS_6 := 250.0
## First twelve fixtures of scripts/level_factory.gd (old/), the minimum depth of each.
const FALLBACK_STARTS := [
	[0, 1, 2, 4, 6, 3, 7, 5, 8], [0, 1, 2, 5, 6, 3, 4, 7, 8], [4, 1, 2, 5, 8, 3, 7, 6, 0],
	[0, 6, 2, 1, 4, 3, 7, 5, 8], [1, 5, 2, 7, 4, 3, 8, 6, 0], [0, 1, 3, 7, 2, 5, 8, 4, 6],
	[4, 1, 2, 5, 8, 3, 0, 7, 6], [1, 3, 0, 7, 2, 5, 8, 4, 6], [4, 1, 3, 7, 2, 5, 0, 8, 6],
	[1, 2, 0, 7, 4, 3, 6, 5, 8], [0, 4, 3, 2, 6, 8, 1, 7, 5], [4, 3, 1, 5, 8, 2, 7, 6, 0],
]
const FALLBACK_DEPTHS := [6, 8, 8, 8, 8, 8, 8, 8, 6, 12, 12, 12]

var checks := 0
var failures := 0
var longest_us := {}
var calls := {}
var total_us := {}


func _initialize() -> void:
	_check_depths()
	_check_stages()
	_check_shuffles()
	_print_timings()
	print("test_guide.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _rows_goal(n: int) -> Array:
	var goal: Array = []
	for i in range(1, n * n):
		goal.append(i)
	goal.append(0)
	return goal


func _shuffle_in_place(rng: RandomNumberGenerator, values: Array) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = values[i]
		values[i] = values[j]
		values[j] = tmp


## A solvable shuffle of the goal's values that is not already the goal.
func _shuffled(rng: RandomNumberGenerator, n: int, goal: Array) -> Array:
	var values := goal.duplicate()
	while true:
		_shuffle_in_place(rng, values)
		if not Rules.solvable(n, values, goal):
			_swap_first_two_tiles(values)
		if values != goal:
			return values
	return values


func _swap_first_two_tiles(values: Array) -> void:
	var a := values.find(1)
	var b := values.find(2)
	var tmp = values[a]
	values[a] = values[b]
	values[b] = tmp


## A goal with the tiles in random order and the gap last.
func _random_goal(rng: RandomNumberGenerator, n: int) -> Array:
	var goal: Array = []
	for i in range(1, n * n):
		goal.append(i)
	_shuffle_in_place(rng, goal)
	goal.append(0)
	return goal


func _note_time(n: int, usec: int) -> void:
	longest_us[n] = maxi(int(longest_us.get(n, 0)), usec)
	calls[n] = int(calls.get(n, 0)) + 1
	total_us[n] = int(total_us.get(n, 0)) + usec


func _apply_pushes(n: int, board: Array, pushes: Array) -> Array:
	var out := board
	for cell in pushes:
		var next: Array = Rules.push(n, out, int(cell))
		if next.is_empty():
			return []
		out = next
	return out


func _earlier_stages_right(n: int, board: Array, goal: Array, all: Array, stage: int) -> bool:
	for s in range(stage):
		for cell in all[s]:
			if int(board[cell]) != int(goal[cell]):
				return false
	return true


## Plays route() to the end, checking each round.
func _play(n: int, start: Array, goal: Array, label: String) -> void:
	var all := Guide.stages(n)
	var board := start.duplicate()
	var rounds := 0
	var last_stage := -1
	while rounds <= MAX_ROUNDS:
		var t0 := Time.get_ticks_usec()
		var step: Dictionary = Guide.route(n, board, goal)
		_note_time(n, Time.get_ticks_usec() - t0)
		if step.is_empty():
			break
		rounds += 1
		var stage := int(step["stage"])
		_check(stage >= last_stage, "%s: stage fell from %d to %d" % [label, last_stage, stage])
		last_stage = stage
		var after := _apply_pushes(n, board, step["pushes"])
		_check(not after.is_empty(), "%s: a push was not possible at stage %d" % [label, stage])
		if after.is_empty():
			return
		board = after
		_check(_earlier_stages_right(n, board, goal, all, stage + 1), "%s: stage %d broke an earlier stage" % [label, stage])
		for cell in step["cells"]:
			_check(int(board[cell]) == int(goal[cell]), "%s: stage %d cell %d not right" % [label, stage, cell])
	_check(Rules.complete(board, goal), "%s: not complete after %d rounds" % [label, rounds])
	_check(rounds <= MAX_ROUNDS, "%s: more than %d rounds" % [label, MAX_ROUNDS])
	_check(Guide.route(n, goal.duplicate(), goal).is_empty(), "%s: route on a complete board is not {}" % label)


func _check_stages() -> void:
	for n in range(3, 7):
		var seen := {}
		for stage in Guide.stages(n):
			for cell in stage:
				seen[int(cell)] = int(seen.get(int(cell), 0)) + 1
		_check(seen.size() == n * n, "stages(%d) do not cover every cell" % n)
		_check(seen.values().all(func(c: int) -> bool: return c == 1), "stages(%d) repeat a cell" % n)
		var last: Array = Guide.stages(n).back()
		_check(last.size() == 9 and last.has(n * n - 1), "stages(%d) last stage is not the 3x3 block with the gap" % n)


func _check_shuffles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for entry in SHUFFLES:
		var n: int = entry[0]
		var goal := _rows_goal(n)
		for i in range(int(entry[1])):
			_play(n, _shuffled(rng, n, goal), goal, "n%d rows #%d" % [n, i])
	for i in range(20):
		var goal := _random_goal(rng, 4)
		_play(4, _shuffled(rng, 4, goal), goal, "n4 random goal #%d" % i)


## Single slides counted over the whole route, which for 3x3 is one stage.
func _slides_to_finish(n: int, start: Array, goal: Array) -> int:
	var board := start.duplicate()
	var total := 0
	for cell in Guide.route(n, board, goal).get("pushes", []):
		total += Rules.line(n, board, int(cell)).size()
		board = Rules.push(n, board, int(cell))
	return total if Rules.complete(board, goal) else -1


func _check_depths() -> void:
	var starts: Array = FALLBACK_STARTS
	var depths: Array = FALLBACK_DEPTHS
	var source := "scripts/level_factory.gd first 12"
	if ResourceLoader.exists(CLASSICS_PATH):
		var constants: Dictionary = (load(CLASSICS_PATH) as GDScript).get_script_constant_map()
		starts = constants["STARTS"]
		depths = constants["DEPTHS"]
		source = "scripts/classics.gd"
		_check(starts.size() == 180 and depths.size() == 180, "classics.gd must hold 180 starts and depths")
	print("3x3 depth check source: %s (%d boards)" % [source, starts.size()])
	var goal := _rows_goal(3)
	for i in range(starts.size()):
		var slides := _slides_to_finish(3, starts[i], goal)
		_check(slides == int(depths[i]), "3x3 board %d: %d slides, shortest %d" % [i, slides, int(depths[i])])


func _print_timings() -> void:
	for n in [3, 4, 5, 6]:
		if not longest_us.has(n):
			continue
		print("route n=%d calls=%d longest_ms=%.2f mean_ms=%.3f" % [
			n, calls[n], longest_us[n] / 1000.0, float(total_us[n]) / calls[n] / 1000.0])
	if longest_us.has(6):
		_check(longest_us[6] / 1000.0 < MAX_MS_6, "route n=6 longest call must stay under %d ms" % int(MAX_MS_6))
