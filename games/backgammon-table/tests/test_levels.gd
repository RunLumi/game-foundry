extends SceneTree
## The four levels against each other and against the computer of 1.0.0 (tests/support), who
## opens in turn. Shares are of games won; with GAMES games one standard error is about 4.5
## in 100 at an even score. `-- --games=1000` measures more closely.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Judge = preload("res://scripts/judge.gd")
const Old = preload("res://tests/support/ai_1_0_0.gd")
var games := 120
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Players 0..3 are today's levels, 10..12 those of 1.0.0.
static func _move(st: Dictionary, who: int) -> Array:
	return Old.choose(st, who - 10) if who >= 10 else AI.choose(st, who)


static func _winner(number: int, players: Array) -> int:
	var st := R.new_game(number)
	for guard in 900:
		if st["phase"] == "roll":
			st = R.roll(st)
		for s in _move(st, players[st["turn"]]):
			st = R.apply_step(st, s)
		if st["phase"] == "over":
			return st["winner"]
		st = R.end_turn(st)
	return -1


## Share of games the first player wins. Each game is played twice with the sides exchanged,
## so both have the same dice.
func share(a: int, b: int) -> float:
	var won: Array = []
	won.resize(games)
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var side := i % 2
		won[i] = 1 if _winner(9000 + i / 2, [a, b] if side == 0 else [b, a]) == side else 0, games)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var s: float = won.reduce(func(x: int, y: int) -> int: return x + y, 0) / float(games)
	print("%s beats %s: %.3f" % [_name(a), _name(b), s])
	return s


func _name(p: int) -> String:
	return "1.0.0 " + Old.LEVELS[p - 10] if p >= 10 else AI.LEVELS[p]


func _initialize() -> void:
	Judge.load_weights()
	Old.budget_ms = 200
	var everything := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			games = int(a.substr(8))
			everything = true
	for k in 3:
		var s := share(k + 1, k)
		expect(s > 0.57, "%s clearly beats %s (%.2f)" % [AI.LEVELS[k + 1], AI.LEVELS[k], s])
	expect(share(3, 11) > 0.6, "Hard beats the Medium of 1.0.0")
	expect(share(0, 10) > 0.6, "Beginner still beats moving at random")
	if everything:
		share(3, 12)
		for k in 3:
			share(k, 11)
	print("test_levels: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
