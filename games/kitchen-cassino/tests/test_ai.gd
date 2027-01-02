extends SceneTree
## The computer player: only legal moves, only what its seat has seen, the same answer for the same
## view and number, three levels that really differ, and fast enough for a phone.
##
## Strength is measured over whole games with fixed seeds. Every seed is played twice with the levels
## in each other's chairs, so neither side gets the better cards. The games run on all cores; each one
## depends only on its seed, so the result is the same on any machine with any number of cores.

const Rules := preload("res://scripts/rules.gd")
const SeatView := preload("res://scripts/seat_view.gd")
const AI := preload("res://scripts/ai.gd")

## The share of games the stronger level must win more than.
const PASS_1_0 := 0.65
const PASS_2_0 := 0.70
const PASS_2_1 := 0.55
## [stronger, weaker, games, share to pass]. Games are whole games to 21. Level 2 thinks for tens of
## milliseconds a move, so its pairings are shorter.
const PAIRINGS := [
	[1, 0, 400, PASS_1_0],
	[2, 0, 16, PASS_2_0],
	[2, 1, 64, PASS_2_1],
]

## A move at level 2 may take this long before the test fails: a guard against a search that has run
## away, not a speed claim. A busy build machine has taken 1.8 s for one move; the measured figures
## (in scripts/ai.gd and docs/ENGINE-NOTES.md) are far below that.
const SLOWEST_MS := 5000.0

var _checks := 0
var _failures := 0
var _finished := 0
var _results: Array = []


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var tests: Array[Callable] = [_test_legal_and_steady, _test_blind, _test_source, _test_sense,
		_test_speed, _test_strength]
	for t in tests:
		t.call()
	if _finished != tests.size():
		_fail("only %d of %d test groups ran to the end" % [_finished, tests.size()])
	print("test_ai: %d checks, %d failures, %.1f s" % [_checks, _failures, (Time.get_ticks_msec() - started) / 1000.0])
	quit(1 if _failures > 0 else 0)


func _fail(message: String) -> void:
	_failures += 1
	if _failures <= 40:
		print("FAIL " + message)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_fail(message)


## Positions met in play: a hand is played with random moves and stopped part way.
func _positions(count: int, first_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = first_seed
	var out: Array = []
	var n := 0
	while out.size() < count:
		n += 1
		var s: Dictionary = Rules.new_hand(first_seed + n, n % 2, {"sweeps": n % 4 != 0})
		var stop := rng.randi_range(0, 47)
		for i in stop:
			var actions: Array = Rules.legal_actions(s)
			# Take when there is something to take, most of the time, so that tables stay real.
			var takes: Array = actions.filter(func(a: Dictionary) -> bool: return a["type"] != "trail")
			var pool: Array = takes if not takes.is_empty() and rng.randf() < 0.7 else actions
			s = Rules.apply(s, pool[rng.randi() % pool.size()])["state"]
			if s["over"]:
				break
		if not s["over"]:
			out.append(s)
	return out


func _test_legal_and_steady() -> void:
	var positions := _positions(300, 100)
	for level in 3:
		for i in positions.size():
			if level == 2 and i % 3 != 0:
				continue
			var s: Dictionary = positions[i]
			var view: Dictionary = SeatView.of(s, s["turn"])
			var before := var_to_str(view)
			var action: Dictionary = AI.choose(view, level, i)
			_check(Rules.check(s, action) == "", "level %d chose an illegal move %s (%s)" % [level, str(action), Rules.check(s, action)])
			_check(AI.choose(view, level, i) == action, "level %d answers differently the second time" % level)
			_check(var_to_str(view) == before, "level %d changed the view" % level)
	var over: Dictionary = positions[0].duplicate(true)
	over["over"] = true
	_check(AI.choose(SeatView.of(over, over["turn"]), 2, 1) == {}, "a finished hand has no move")
	var waiting: Dictionary = positions[0]
	_check(AI.choose(SeatView.of(waiting, 1 - waiting["turn"]), 1, 1) == {}, "it is not this seat's turn")
	_finished += 1


## The same view from two different worlds: the hidden cards moved about, the seed changed. A player
## that could reach the pack or the other hand would answer differently somewhere.
func _test_blind() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var positions := _positions(150, 5000)
	var compared := 0
	for i in positions.size():
		var s: Dictionary = positions[i]
		var me: int = s["turn"]
		var other: int = 1 - me
		var t: Dictionary = s.duplicate(true)
		var hidden: Array = t["pack"].slice(int(t["next_card"]))
		hidden.append_array(t["hands"][other])
		for k in range(hidden.size() - 1, 0, -1):
			var j := rng.randi() % (k + 1)
			var held = hidden[k]
			hidden[k] = hidden[j]
			hidden[j] = held
		var count: int = t["hands"][other].size()
		t["hands"][other] = hidden.slice(0, count)
		t["pack"] = t["pack"].slice(0, int(t["next_card"])) + hidden.slice(count)
		t["seed"] = int(t["seed"]) + 1000003
		var a: Dictionary = SeatView.of(s, me)
		var b: Dictionary = SeatView.of(t, me)
		_check(a == b, "two worlds that look the same give two views")
		for level in 3:
			if level == 2 and i % 2 != 0:
				continue
			compared += 1
			_check(AI.choose(a, level, i) == AI.choose(b, level, i), "level %d saw through the back of a card" % level)
	_check(compared > 300, "too few comparisons")
	_finished += 1


func _test_source() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ai.gd")
	_check(source.length() > 1000, "ai.gd not read")
	for forbidden in ["deal.gd", "Deal.", "SeatView.of", "\"pack\"", "\"seed\"", "\"hands\"][1", "next_card", "new_hand", "replay", "Crypto", "Time.get", "randomize", "static var"]:
		_check(not source.contains(forbidden), "ai.gd contains " + forbidden)
	_finished += 1


## A few positions where there is no doubt.
func _test_sense() -> void:
	var s: Dictionary = Rules.new_hand(1, 1, {})
	# The 10 of diamonds lies there and the computer holds a ten: a sweep of two tens.
	s["hands"] = [[9, 14], [25, 38]]
	s["table"] = [22]
	s["builds"] = []
	for level in [1, 2]:
		var a: Dictionary = AI.choose(SeatView.of(s, 0), level, 3)
		_check(a == {"type": "capture", "card": 9, "loose": [22], "builds": []}, "level %d left the 10 of diamonds: %s" % [level, str(a)])
	# One card, nothing to take: lay it down.
	s["hands"] = [[12], [25]]
	s["table"] = [1]
	for level in 3:
		_check(AI.choose(SeatView.of(s, 0), level, 3) == {"type": "trail", "card": 12}, "level %d with one move" % level)
	_finished += 1


func _test_speed() -> void:
	var positions := _positions(120, 9000)
	# The heaviest moment is the first card of a deal; add some of those.
	for n in 20:
		positions.append(Rules.new_hand(31000 + n, n % 2, {}))
	var total := 0.0
	var worst := 0.0
	var light := 0.0
	for i in positions.size():
		var s: Dictionary = positions[i]
		var view: Dictionary = SeatView.of(s, s["turn"])
		var t0 := Time.get_ticks_usec()
		AI.choose(view, 2, i)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		total += ms
		worst = maxf(worst, ms)
		t0 = Time.get_ticks_usec()
		AI.choose(view, 1, i)
		light += (Time.get_ticks_usec() - t0) / 1000.0
	print("  level 2: mean %.1f ms, longest %.1f ms per move over %d positions; level 1: mean %.2f ms" % [total / positions.size(), worst, positions.size(), light / positions.size()])
	_check(worst < SLOWEST_MS, "level 2 took %.0f ms for one move" % worst)
	_finished += 1


## One whole game to 21. Returns 0 or 1, the seat that won, and the number of hands.
func _play_game(levels: Array, game_seed: int) -> Dictionary:
	var game: Dictionary = Rules.match_new({})
	var dealer := game_seed % 2
	var hands := 0
	var ply := 0
	while game["winner"] < 0 and hands < 30:
		var s: Dictionary = Rules.new_hand(game_seed * 100 + hands, dealer, game["options"])
		while not s["over"]:
			var seat: int = s["turn"]
			ply += 1
			var result: Dictionary = Rules.apply(s, AI.choose(SeatView.of(s, seat), levels[seat], game_seed * 1000 + ply))
			if result.has("error"):
				return {"winner": -1, "hands": hands, "error": result["error"]}
			s = result["state"]
		game = Rules.match_apply(game, Rules.score(s))
		dealer = 1 - dealer
		hands += 1
	return {"winner": game["winner"], "hands": hands, "points": game["points"]}


## Game i of a pairing: games 2k and 2k + 1 share their deals, with the levels swapped.
func _run_game(i: int, strong: int, weak: int) -> void:
	var chair := i % 2
	var levels: Array = [strong, weak] if chair == 0 else [weak, strong]
	var result := _play_game(levels, 40000 + i / 2)
	result["strong_won"] = result["winner"] == chair
	_results[i] = result


func _test_strength() -> void:
	for pairing in PAIRINGS:
		var strong: int = pairing[0]
		var weak: int = pairing[1]
		var games: int = pairing[2]
		var started := Time.get_ticks_msec()
		_results = []
		_results.resize(games)
		var group := WorkerThreadPool.add_group_task(_run_game.bind(strong, weak), games)
		WorkerThreadPool.wait_for_group_task_completion(group)
		var won := 0
		var hands := 0
		var broken := 0
		var margin := 0
		for i in games:
			var result: Variant = _results[i]
			if result == null or result["winner"] < 0:
				broken += 1
				continue
			hands += result["hands"]
			won += 1 if result["strong_won"] else 0
			margin += result["points"][i % 2] - result["points"][1 - i % 2]
		var share := float(won) / games
		print("  level %d beat level %d in %d of %d games (%.1f%%), %d hands, mean margin %+.2f points, %.1f s" % [strong, weak, won, games, share * 100.0, hands, float(margin) / games, (Time.get_ticks_msec() - started) / 1000.0])
		_check(broken == 0, "%d games did not finish" % broken)
		_check(share > pairing[3], "level %d won only %.1f%% against level %d, needs over %.0f%%" % [strong, share * 100.0, weak, pairing[3] * 100.0])
	_finished += 1
