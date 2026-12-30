extends SceneTree
## The dice (scripts/fate.gd): the same seed gives the same dice, every face comes up one time in
## six, neighbours are independent, and in the real game nothing the player does changes a die.
const Fate = preload("res://scripts/fate.gd")
const Daily = preload("res://scripts/daily.gd")
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Chi-square of face counts against equal shares; 5 degrees of freedom, 30 is about 1 in 70,000.
func _chi(counts: Array) -> float:
	var n: float = counts.reduce(func(a: int, b: int) -> int: return a + b, 0)
	var x := 0.0
	for c in counts:
		x += pow(float(c) - n / 6.0, 2) / (n / 6.0)
	return x


func _fairness() -> void:
	var all := [0, 0, 0, 0, 0, 0]
	var by_place := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
	var by_roll := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
	var pairs := {}
	var yatzy := 0
	var hands := 0
	var before := 0
	for s in range(1, 1026):
		for turn in 13:
			for roll in 3:
				var hand := {}
				for place in 5:
					var v := Fate.die(s, 0, turn, roll, place)
					if v < 1 or v > 6:
						expect(false, "a die shows 1 to 6 (%d)" % v)
					all[v - 1] += 1
					by_place[place][v - 1] += 1
					by_roll[roll][v - 1] += 1
					if before > 0:
						pairs[before * 10 + v] = int(pairs.get(before * 10 + v, 0)) + 1
					before = v
					hand[v] = true
				hands += 1
				yatzy += 1 if hand.size() == 1 else 0
	var total: int = all.reduce(func(a: int, b: int) -> int: return a + b, 0)
	print("dice=%d chi=%.2f five alike %d of %d hands (expected %.1f)" % [total, _chi(all), yatzy, hands, hands / 1296.0])
	for c in all:
		expect(absf(c * 6.0 / total - 1.0) < 0.015, "each face is one in six (%d of %d)" % [c, total])
	for list in [all] + by_place + by_roll:
		expect(_chi(list) < 30.0, "faces are even (chi-square %.1f)" % _chi(list))
	var x := 0.0
	for k in pairs:
		x += pow(pairs[k] - total / 36.0, 2) / (total / 36.0)
	expect(pairs.size() == 36 and x < 80.0, "one die says nothing about the next (chi-square %.1f, 35 degrees)" % x)
	expect(absf(yatzy - hands / 1296.0) < 5.0 * sqrt(hands / 1296.0), "five alike come up as often as they should")


func _pure() -> void:
	# Written down on 2026-12-30. Changing the stream would change saved games and shared daily dice.
	expect(Fate.roll(1, 0, 0, 0, [], 0) == FIXED_ONE, "seed 1 keeps its first roll: %s" % [Fate.roll(1, 0, 0, 0, [], 0)])
	expect(Fate.roll(Fate.SEED_MAX, 1, 14, 2, [], 0) == FIXED_MAX, "the largest seed too: %s" % [Fate.roll(Fate.SEED_MAX, 1, 14, 2, [], 0)])
	expect(Daily.seed_for(30) == FIXED_DAY, "the seed of day 30: %d" % Daily.seed_for(30))
	var kept := Fate.roll(9, 0, 2, 1, [1, 2, 3, 4, 5], 0b10101)
	expect(kept[0] == 1 and kept[2] == 3 and kept[4] == 5, "kept dice stay")
	expect(kept[1] == Fate.die(9, 0, 2, 1, 1) and kept[3] == Fate.die(9, 0, 2, 1, 3), "the others take their own next value")
	var seeds := {}
	for d in range(-3, 800):
		seeds[Daily.seed_for(d)] = true
	expect(seeds.size() == 803, "every day has its own seed")
	for s in seeds:
		expect(int(JSON.parse_string(JSON.stringify({"s": s}))["s"]) == s, "a seed survives the save file")
	expect(Fate.counted([0, 0, 0, 0, 0, 0], [6, 6, 1, 2, 3], [0, 2]) == [1, 0, 0, 0, 0, 1], "only dice that moved are counted")
	expect(Daily.week(Daily.mark(Daily.mark([28], 30), 30), 30) == [false, false, false, false, true, false, true], "the week row")


func _new_scene() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	return s


## The same game four ways: straight, with undo, with a restart in the middle, and after hints.
func _nothing_changes_a_die() -> void:
	var expected: Array = []
	for how in ["straight", "undo", "restart", "hint"]:
		_clear()
		var g := _new_scene()
		await _settle()
		g.start_game(0, 0, 4242)
		var seen: Array = []
		for t in 6:
			g.roll()
			if how == "hint":
				g.hint()
			g.toggle_hold(t % 5)
			g.roll()
			seen.append(g.dice.duplicate())
			if how == "undo":
				g.score_box(R.boxes(0)[12 - t], true)
				g.undo_last()
				expect(g.dice == seen[-1], "undo gives the same dice back")
			g.score_box(R.boxes(0)[t], true)
			if how == "restart":
				g.queue_free()
				await _settle(2)
				g = _new_scene()
				await _settle(2)
		if expected.is_empty():
			expected = seen
		expect(seen == expected, "%s: the dice are the same" % how)
		g.queue_free()
		await _settle(2)
	_clear()


func _shared_dice() -> void:
	_clear()
	var g := _new_scene()
	await _settle()
	for same in [true, false]:
		g.set_same_dice(same)
		g.start_game(1, 0, 777)
		expect(g.shared == same, "the switch decides for a new game")
		var firsts := [[], []]
		var n := 0
		while firsts[1].size() < 4 and n < 4000:
			if g.maren_on:
				if g.rolls == 1 and firsts[1].size() < firsts[0].size():
					firsts[1].append(g.dice.duplicate())
			elif g.dice.is_empty():
				g.roll()
				firsts[0].append(g.dice.duplicate())
				g.score_box(R.legal_boxes(0, g.dice, g.cards[0])[0], true)
			await process_frame
			n += 1
		expect(firsts[1].size() == 4, "Maren took four turns")
		expect((firsts[0].slice(0, 4) == firsts[1]) == same, "same dice for both: %s" % same)
	g.start_game(1, 0, 5)
	g.set_same_dice(true)
	expect(not g.shared, "the switch never changes the dice of a game that has begun")
	g.queue_free()
	await _settle(2)
	_clear()


func _sum(g: Node) -> int:
	return g.rolled[0].reduce(func(a: int, b: int) -> int: return a + b, 0)


func _tally() -> void:
	_clear()
	var g := _new_scene()
	await _settle()
	g.start_game(0, 0, 99)
	g.roll()
	expect(_sum(g) == 5, "a first roll counts five dice")
	g.toggle_hold(0)
	g.toggle_hold(1)
	g.roll()
	expect(_sum(g) == 8, "kept dice are not counted again")
	g.qa_mode("win")
	var before: int = _sum(g)
	g.play_again_same_dice()
	g.roll()
	expect(_sum(g) == before + 5, "every die is counted, also when the same dice are played again")
	g.queue_free()
	await _settle(2)
	_clear()


func _run() -> void:
	_pure()
	_fairness()
	await _nothing_changes_a_die()
	await _shared_dice()
	await _tally()
	print("test_fate checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


const FIXED_ONE := [3, 2, 5, 4, 6]
const FIXED_MAX := [1, 4, 6, 3, 2]
const FIXED_DAY := 333944574
