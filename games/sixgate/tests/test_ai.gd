extends SceneTree
## The computer players: always legal, never look at dice to come, and the sharp level
## beats the easy one over a seeded batch. The hint's reason is a fact on the board.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_legal_everywhere()
	_sharp_beats_easy()
	_four_sided_sharp()
	_steady_priorities()
	_danger()
	_hints_are_true()
	_no_peeking()
	print("ai checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Plays a game; levels[side] is the level of that seat. Returns the winner.
func play(game_seed: int, levels: Array, tokens: int, blocks: bool, check: bool = false) -> int:
	var active: Array = levels.map(func(l: String) -> bool: return l != "")
	var st := R.new_game(game_seed, active, tokens, blocks, true, active.find(true))
	var rng := RandomNumberGenerator.new()
	rng.seed = game_seed * 7 + 1
	var steps := 0
	while not R.is_over(st) and steps < 30000:
		steps += 1
		if st["die"] == 0:
			st = R.roll(st)
			continue
		var t := AI.choose(st, levels[st["turn"]], rng)
		if check:
			expect(t in R.legal(st), "%s chose a legal token" % levels[st["turn"]])
		var next := R.move(st, t)
		if next == st:
			expect(false, "an illegal move stops the game")
			return -1
		st = next
	if check:
		expect(R.is_over(st), "the game ends")
	return R.winner(st)


func _legal_everywhere() -> void:
	for g in 24:
		play(300 + g, [AI.LEVELS[g % 3], AI.LEVELS[(g + 1) % 3], AI.LEVELS[(g + 2) % 3] if g % 2 == 0 else "", "sharp"], 4 if g % 2 == 0 else 2, g % 3 == 0, true)
	var empty := R.new_game(1, [true, true, false, false], 4, false, false, 0)
	expect(AI.choose(empty, "sharp", RandomNumberGenerator.new()) == -1, "nothing to choose before a roll")


func _sharp_beats_easy() -> void:
	var sharp := 0
	var games := 200
	for g in games:
		var seats: Array = ["sharp", "", "easy", ""] if g % 2 == 0 else ["easy", "", "sharp", ""]
		var w := play(9000 + g, seats, 4, false)
		sharp += 1 if w >= 0 and seats[w] == "sharp" else 0
	print("sharp beat easy in %d of %d games" % [sharp, games])
	expect(sharp >= int(games * 0.62), "sharp beats easy clearly (%d of %d)" % [sharp, games])
	var steady := 0
	for g in games:
		var seats: Array = ["steady", "", "easy", ""] if g % 2 == 0 else ["easy", "", "steady", ""]
		var w := play(12000 + g, seats, 4, false)
		steady += 1 if w >= 0 and seats[w] == "steady" else 0
	print("steady beat easy in %d of %d games" % [steady, games])
	expect(steady >= int(games * 0.55), "steady beats easy (%d of %d)" % [steady, games])
	var top := 0
	for g in games:
		var seats: Array = ["sharp", "", "steady", ""] if g % 2 == 0 else ["steady", "", "sharp", ""]
		var w := play(15000 + g, seats, 4, false)
		top += 1 if w >= 0 and seats[w] == "sharp" else 0
	print("sharp beat steady in %d of %d games" % [top, games])
	expect(top >= int(games * 0.5), "sharp is at least as good as steady (%d of %d)" % [top, games])


## Four sides, four tokens: sharp seats (two of four, rotating so no seat is favoured) against
## steady seats. The whole-position evaluation must win clearly more than half the games.
func _four_sided_share() -> float:
	var pairs := [[0, 2], [1, 3], [0, 1], [2, 3]]
	var sharp := 0
	var games := 400
	for g in games:
		var seats: Array = ["steady", "steady", "steady", "steady"]
		for s in pairs[g % 4]:
			seats[s] = "sharp"
		var w := play(21000 + g, seats, 4, false)
		sharp += 1 if w >= 0 and seats[w] == "sharp" else 0
	return float(sharp) / games


func _four_sided_sharp() -> void:
	var share := _four_sided_share()
	print("four-sided: sharp seats won %.1f%% of 400 games" % (share * 100.0))
	expect(share > 0.53, "sharp seats win clearly more than half of four-sided games (%.3f)" % share)

func _seed_for(want: Array) -> int:
	for s in range(1, 4000000):
		var ok := true
		for i in want.size():
			if R.die_at(s, i) != want[i]:
				ok = false
				break
		if ok:
			return s
	return -1


func _game(pos: Array, die: int, blocks: bool = false) -> Dictionary:
	var st := R.new_game(_seed_for([die]), [true, true, false, false], 4, blocks, false, 0)
	for s in 2:
		for t in 4:
			st["pos"][s][t] = pos[s][t]
	return R.roll(st)


func _steady_priorities() -> void:
	var rng := RandomNumberGenerator.new()
	# Token 0 can capture (square 14), token 1 can leave the yard... with a 4 only one of them.
	var st := _game([[10, 30, -1, -1], [1, -1, -1, -1]], 4)
	expect(AI.choose(st, "steady", rng) == 0, "steady captures before it advances")
	st = _game([[10, -1, -1, -1], [40, -1, -1, -1]], 6)
	expect(AI.choose(st, "steady", rng) == 1, "steady leaves the yard before a plain move")
	st = _game([[4, 31, -1, -1], [-1, -1, -1, -1]], 4)
	expect(AI.choose(st, "steady", rng) == 0, "steady takes the star before a plain move")
	st = _game([[4, 30, -1, -1], [-1, -1, -1, -1]], 3)
	expect(AI.choose(st, "steady", rng) == 1, "with nothing else, steady moves the token furthest on")


func _danger() -> void:
	# Side 1 at its progress 1 stands on square 14. Side 0 at progress 17 is 3 ahead of it.
	var st := _game([[17, -1, -1, -1], [1, -1, -1, -1]], 1)
	expect(AI.danger(st, 0, 17) == 1, "a token three squares ahead of another colour is in reach")
	expect(AI.danger(st, 0, 21) == 0, "a star is never in danger")
	expect(AI.danger(st, 0, 22) == 0, "eight squares ahead is out of reach of one die")
	expect(AI.danger(st, 0, 52) == 0 and AI.danger(st, 0, R.YARD) == 0, "home column and yard are out of reach")
	# Side 1 at progress 49 is about to turn into its home column: it cannot reach past 50.
	var turn := _game([[14, -1, -1, -1], [49, -1, -1, -1]], 1)
	expect(R.square_of(1, 49) == 10 and AI.danger(turn, 0, 14) == 0, "a token turning for home cannot reach squares past its last one")
	# Sharp steps out of reach rather than further on.
	var rng := RandomNumberGenerator.new()
	var flee := _game([[17, 40, -1, -1], [1, -1, -1, -1]], 4)
	expect(AI.choose(flee, "sharp", rng) == 0, "sharp moves the token that is in reach onto the star")


func _hints_are_true() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for g in 40:
		var st := R.new_game(700 + g, [true, true, g % 2 == 0, true], 4, g % 3 == 0, true, 0)
		var steps := 0
		while not R.is_over(st) and steps < 4000:
			steps += 1
			if st["die"] == 0:
				st = R.roll(st)
				continue
			var h := AI.hint(st)
			var pv := R.preview(st, h["token"])
			seen[h["kind"]] = true
			expect(not pv.is_empty(), "the hint is a legal move")
			match h["kind"]:
				"only":
					expect(R.choices(st).size() == 1, "only: there is one choice")
				"home", "capture", "enter", "safe", "block":
					expect(pv["kind"] == h["kind"], "%s: the move really does that" % h["kind"])
				"escape":
					expect(AI.danger(st, st["turn"], pv["from"]) > 0 and AI.danger(R.move(st, h["token"]), st["turn"], pv["to"]) == 0, "escape: in reach before, out of reach after")
				"advance":
					expect(pv["kind"] == "move", "advance: a plain move")
				_:
					expect(false, "unknown hint kind %s" % h["kind"])
			var l := R.choices(st)
			st = R.move(st, l[rng.randi_range(0, l.size() - 1)])
	for kind in ["only", "home", "capture", "enter", "safe", "escape", "advance", "block"]:
		expect(seen.has(kind), "the batch shows a hint of kind %s" % kind)


## The same position with a different seed (so different dice to come) gets the same answer.
func _no_peeking() -> void:
	var rng := RandomNumberGenerator.new()
	var a := R.new_game(11, [true, true, true, true], 4, false, true, 0)
	for _i in 400:
		if R.is_over(a):
			break
		if a["die"] == 0:
			a = R.roll(a)
			continue
		var b := a.duplicate(true)
		b["seed"] = int(a["seed"]) + 12345
		for level in ["steady", "sharp"]:
			expect(AI.choose(a, level, rng) == AI.choose(b, level, rng), "%s does not look at dice to come" % level)
		expect(AI.hint(a) == AI.hint(b), "the hint does not look at dice to come")
		a = R.move(a, AI.choose(a, "steady", rng))
	var src := FileAccess.get_file_as_string("res://scripts/ai.gd")
	expect(not src.contains("die_at") and not src.contains("\"seed\"") and not src.contains("\"rolls\""), "ai.gd never reads the dice generator, the seed or the roll count")
