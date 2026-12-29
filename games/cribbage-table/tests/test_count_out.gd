extends SceneTree
## The first to 121 wins at once: in the count (the hands after the one that reaches 121 are not
## counted, whoever deals), in the pegging (the win sheet opens), and across 300 full matches played
## with the computer's hint for you. Reduced motion is on, so every count finishes at once.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"

var failures := 0
var checks := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog, test_count_out did not finish in 170 s")
		quit(1))
	call_deferred("run")


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	await _count_cases(scene)
	await _pegging_wins(scene)
	await _matches(scene)
	scene.sheets.close_sheets()
	scene.queue_free()
	await create_timer(0.1).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("test_count_out checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Sets a count-ready position: both hands kept, the crib and the starter on the table.
func _set_count(scene, scores: Array, dealer: int, kept: Array, crib: Array, starter: int) -> void:
	scene.sheets.close_sheets()
	scene.count_timer.stop()
	scene.phase = "peg"
	scene.dealer = dealer
	scene.scores = scores.duplicate()
	scene.before = scores.duplicate()
	scene.hands = [[], []]
	scene.kept = [kept[0].duplicate(), kept[1].duplicate()]
	scene.crib = crib.duplicate()
	scene.starter = starter
	scene.count_steps = []
	scene.count_index = 0
	scene.seq = []
	scene.total = 0
	scene.selected = []
	scene.held = []
	scene.undo_stack = []


## A seeded deal of two kept hands, a crib and a starter that satisfies `want` (a Callable of the dict).
func _find(rng: RandomNumberGenerator, want: Callable) -> Dictionary:
	for trial in 5000:
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var deal := {"a": d.slice(0, 4), "b": d.slice(4, 8), "crib": d.slice(8, 12), "starter": d[12]}
		deal["pa"] = int(R.hand_points(deal["a"], deal["starter"])["total"])
		deal["pb"] = int(R.hand_points(deal["b"], deal["starter"])["total"])
		deal["pc"] = int(R.hand_points(deal["crib"], deal["starter"], true)["total"])
		if want.call(deal):
			return deal
	push_error("FAIL: no seeded deal matched the case")
	failures += 1
	return {"a": [0, 1, 2, 3], "b": [4, 5, 6, 7], "crib": [8, 9, 10, 11], "starter": 12, "pa": 0, "pb": 0, "pc": 0}


func _count_cases(scene) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 121
	# (1) The computer, not the dealer, reaches 121 first from 118: you (the dealer) are not counted.
	var d := _find(rng, func(x: Dictionary) -> bool: return x["pb"] >= 3 and x["pa"] >= 3)
	_set_count(scene, [118, 118], 0, [d["a"], d["b"]], d["crib"], d["starter"])
	scene.count_round()
	expect(scene.winner() == 1, "computer non-dealer at 118 wins the count")
	expect(scene.scores[0] == 118, "dealer stays at 118 once the computer has won, got %d" % scene.scores[0])
	expect(scene.scores[1] == 121, "computer's score is 121 at the win, got %d" % scene.scores[1])
	expect(not scene.count_steps.is_empty() and scene.count_steps.all(func(s: Dictionary) -> bool: return s["stage"] == 0),
		"only the computer's hand is on the count steps")
	expect(scene.last_hand["counts"] == 1, "one hand was counted, got %s" % scene.last_hand["counts"])
	scene.count_index = scene.count_steps.size()
	expect(scene.phase == "finished", "phase is finished after the winning count")

	# (2) The mirror: you, not the dealer, reach 121 from 118.
	d = _find(rng, func(x: Dictionary) -> bool: return x["pa"] >= 3 and x["pb"] >= 3)
	_set_count(scene, [118, 118], 1, [d["a"], d["b"]], d["crib"], d["starter"])
	scene.count_round()
	expect(scene.winner() == 0, "you, the non-dealer at 118, win the count")
	expect(scene.scores[1] == 118, "computer dealer stays at 118, got %d" % scene.scores[1])
	expect(scene.count_steps.all(func(s: Dictionary) -> bool: return s["stage"] == 0), "only your hand is on the count steps")
	expect(scene.last_hand["counts"] == 1, "mirror: one hand counted")

	# (3) The dealer reaches 121 with its hand, before the crib: the crib is not counted.
	d = _find(rng, func(x: Dictionary) -> bool: return x["pa"] >= 3 and x["pc"] >= 3)
	_set_count(scene, [118, 90], 0, [d["a"], d["b"]], d["crib"], d["starter"])
	scene.count_round()
	expect(scene.winner() == 0, "dealer wins with its hand")
	expect(scene.scores[1] == 90 + int(d["pb"]), "non-dealer scores only its hand, got %d" % scene.scores[1])
	expect(scene.count_steps.all(func(s: Dictionary) -> bool: return s["stage"] < 2), "no crib line is on the count")
	expect(scene.last_hand["counts"] == 2, "dealer win before the crib: two hands counted, got %s" % scene.last_hand["counts"])

	# (4) The dealer's hand scores 2 at most, so the crib is what wins.
	d = _find(rng, func(x: Dictionary) -> bool: return x["pa"] <= 2 and x["pc"] >= 3)
	_set_count(scene, [118, 90], 0, [d["a"], d["b"]], d["crib"], d["starter"])
	scene.count_round()
	expect(scene.winner() == 0 and scene.scores[0] == 121, "dealer wins with the crib, got %d" % scene.scores[0])
	expect(scene.count_steps.any(func(s: Dictionary) -> bool: return s["stage"] == 2), "the crib lines are on the count")
	expect(scene.last_hand["counts"] == 3, "crib win: three hands counted, got %s" % scene.last_hand["counts"])

	# (5) Nobody reaches 121: both start at 60, and the most any one player can score is 58.
	d = _find(rng, func(_x: Dictionary) -> bool: return true)
	_set_count(scene, [60, 60], 0, [d["a"], d["b"]], d["crib"], d["starter"])
	scene.count_round()
	expect(scene.winner() == -1 and scene.phase == "counted", "no winner, the hand is counted")
	expect(scene.scores[1] == 60 + int(d["pb"]) and scene.scores[0] == 60 + int(d["pa"]) + int(d["pc"]),
		"scores after an ordinary count: %s" % [scene.scores])
	expect(scene.last_hand["counts"] == 3 and scene.dealer == 1, "all three hands counted and the deal passes")
	scene.count_index = scene.count_steps.size()
	for p in 2:
		expect(scene.shown_score(p) == scene.scores[p], "shown score equals the score once the count is over (player %d)" % p)
	await process_frame


## (c) A win in the pegging opens the win sheet; a win for the computer and for you.
func _pegging_wins(scene) -> void:
	scene.sheets.close_sheets()
	# The computer plays the seven of diamonds onto your seven of clubs: a pair, 2 points, 121 from 120.
	scene.phase = "peg"
	scene.dealer = 0
	scene.scores = [0, 120]
	scene.before = [0, 118]
	scene.hands = [[12], [19]]
	scene.kept = [[12], [19]]
	scene.crib = [1, 2, 3, 4]
	scene.starter = 40
	scene.seq = [6]
	scene.total = 7
	scene.turn = 1
	scene.last = 0
	scene.passed = [false, false]
	scene.advance()
	expect(scene.phase == "finished" and scene.winner() == 1, "computer's pegging point ends the match")
	await create_timer(0.05).timeout
	await process_frame
	await process_frame
	expect(scene.sheets.is_open() and scene.sheets.page == "win", "win sheet opens after the computer wins in the pegging")
	scene.sheets.close_sheets()

	# Yours: the seven of diamonds from your hand makes the pair and 121 from 120.
	scene.phase = "peg"
	scene.scores = [120, 0]
	scene.before = [118, 0]
	scene.hands = [[19], [12]]
	scene.kept = [[19], [12]]
	scene.seq = [6]
	scene.total = 7
	scene.turn = 0
	scene.last = 1
	scene.passed = [false, false]
	scene.human_play(19)
	expect(scene.phase == "finished" and scene.winner() == 0, "your pegging point ends the match")
	await create_timer(0.05).timeout
	await process_frame
	await process_frame
	expect(scene.sheets.is_open() and scene.sheets.page == "win", "win sheet opens after you win in the pegging")
	scene.sheets.close_sheets()


## (b) 300 whole matches (or as many as fit in 40 s, at least 60) played by hint for you.
func _matches(scene) -> void:
	var started := Time.get_ticks_msec()
	var played := 0
	var stalls := 0
	var last_winner := -1
	scene.qa_reset(5000)
	while played < 300 and (Time.get_ticks_msec() - started < 40000 or played < 60):
		var prev: Array = [0, 0]
		var guard := 0
		while scene.phase != "finished" and guard < 2000:
			guard += 1
			match scene.phase:
				"discard":
					var cards: Array = scene.advice()["cards"]
					scene.pick(cards[0])
					scene.pick(cards[1])
					scene.discard()
				"peg":
					if scene.turn != 0:
						stalls += 1
						break
					scene.human_play(scene.advice()["cards"][0])
				"counted":
					scene.count_index = scene.count_steps.size()
					for p in 2:
						if scene.shown_score(p) != scene.scores[p]:
							failures += 1
							push_error("FAIL: shown score %d differs from score %d after the count" % [scene.shown_score(p), scene.scores[p]])
					scene.deal()
			for p in 2:
				if scene.scores[p] < prev[p] or scene.scores[p] > 121:
					failures += 1
					push_error("FAIL: score of player %d went from %d to %d" % [p, prev[p], scene.scores[p]])
				prev[p] = scene.scores[p]
		if scene.phase != "finished" or guard >= 2000:
			failures += 1
			push_error("FAIL: match %d did not finish" % played)
			break
		var reached := 0
		for p in 2:
			if scene.scores[p] >= 121:
				reached += 1
			expect(scene.scores[p] <= 121, "score stays at or below 121 (match %d)" % played)
		expect(reached == 1 and scene.winner() >= 0, "exactly one player reaches 121 (match %d)" % played)
		played += 1
		last_winner = scene.winner()
		await process_frame
		scene.sheets.close_sheets()
		scene.restart()
		expect(scene.dealer == 1 - last_winner, "restart: the loser deals (match %d)" % played)
	expect(played >= 60, "at least 60 matches played, got %d" % played)
	expect(stalls == 0, "no match stalled on the computer's turn (%d)" % stalls)
	print("matches played=%d in %.1f s" % [played, (Time.get_ticks_msec() - started) / 1000.0])
	# (d) After each match restart() lets the loser deal; checked here for the last one of the loop.
	expect(last_winner >= 0 and scene.dealer == 1 - last_winner, "restart: the loser of the last match deals")
	expect(scene.scores == [0, 0] and scene.phase == "discard", "restart starts a fresh match")
	scene.sheets.close_sheets()
