extends SceneTree
## Play this deal again (practice) on the real scene: the same four hands and the same dealer;
## the same bid and the same plays give the same score lines, also when the running bags crossed 10
## in the real hand; a practice hand changes no score, bag, hand number or record; relaunch keeps
## practice; Leave practice and Next hand return to the real game; a practice of the hand that ends
## the game leaves the game counted once; set_length waits for the next game.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://spades_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: practice watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _sorted(a: Array) -> Array:
	var out := a.duplicate()
	out.sort()
	return out


func _record(scene: Node) -> Dictionary:
	return {"scores": scene.scores.duplicate(), "bags": scene.bags.duplicate(), "hand_no": scene.hand_no,
		"best_hand": scene.best_hand, "nils": scene.nils_made, "games": scene.games_played,
		"won": scene.games_won, "recorded": scene.game_recorded}


## Plays to the end of the hand. The player bids `bid` (-1: the hint's bid) and, when `learn` is
## set, plays the hint's cards and records them in `script`; otherwise it plays `script` in order.
func _play(scene: Node, bid: int, script: Array, learn: bool) -> void:
	var guard := 0
	var k := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.phase == "bid" and scene.turn == 0:
			if bid >= 0:
				scene.pick_bid(bid)
			else:
				scene.hint()
			scene.confirm_bid()
		elif scene.phase == "play" and scene.turn == 0:
			var c := -1
			if learn:
				scene.hint()
				c = scene.hint_card
				script.append(c)
			else:
				if k >= script.size():
					expect(false, "the script runs out before the hand ends")
					return
				c = script[k]
				k += 1
			scene.play_human(c)
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 300, "a hand finishes")


## Plays until the player's turn in the middle of play, with `cards` cards already played.
func _play_until_mid(scene: Node, cards: int) -> void:
	var guard := 0
	while not (scene.phase == "play" and scene.turn == 0 and scene.seen.size() >= cards) \
			and scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.phase == "bid" and scene.turn == 0:
			scene.hint()
			scene.confirm_bid()
		elif scene.phase == "play" and scene.turn == 0:
			scene.hint()
			scene.play_human(scene.hint_card)
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()


## What the real hand was: the deal, the bid, the cards the player played, and its outcome.
func _real(scene: Node, dealt: Array, script: Array, bags_before: Array) -> Dictionary:
	return {"dealt": dealt, "script": script.duplicate(), "bid": scene.bids[0], "bids": scene.bids.duplicate(),
		"lines": scene.result["lines"].duplicate(true), "delta": scene.result["delta"].duplicate(),
		"tricks": scene.tricks.duplicate(), "log_hands": scene.hand_log["hands"].duplicate(true),
		"log_tricks": scene.hand_log["tricks"].duplicate(true), "dealer": scene.hand_log["dealer"],
		"record": _record(scene), "bags_before": bags_before.duplicate()}


## Practice of the hand in `real`: the same deal, the same bid and plays, the same score lines,
## and no change to any record.
func _check_practice(scene: Node, real: Dictionary, undo_check: bool, tag: String) -> void:
	scene.replay_deal()
	expect(scene.practice, "%s: replay starts a practice hand" % tag)
	expect(scene.phase == "bid", "%s: the practice hand starts with the bidding" % tag)
	for s in 4:
		expect(_sorted(scene.hands[s]) == _sorted(real["log_hands"][s]), "%s: practice seat %d has the same cards" % [tag, s])
	expect(scene.hand_log["dealer"] == real["dealer"], "%s: practice has the same dealer" % tag)
	expect(scene.hand_log["hands"] == real["log_hands"], "%s: practice deal is the same four hands" % tag)
	expect(scene.bags_before == real["bags_before"], "%s: practice scores against the bags the hand was dealt with" % tag)
	if undo_check:
		scene.pick_bid(int(real["bid"]))
		scene.confirm_bid()
		expect(scene.can_undo(), "%s: undo is available in practice" % tag)
		scene.undo()
		expect(scene.practice and scene.phase == "bid" and scene.bids[0] == -1 and scene.turn == 0, "%s: undo gives the bid back in practice" % tag)
	_play(scene, int(real["bid"]), real["script"].duplicate(), false)
	expect(scene.phase == "hand_end" and scene.practice, "%s: the practice hand ends" % tag)
	expect(scene.bids == real["bids"], "%s: the practice bids are the bids of the real hand" % tag)
	expect(scene.result["lines"] == real["lines"], "%s: the practice score lines are the real hand's" % tag)
	expect(scene.result["delta"] == real["delta"], "%s: the practice score change is the real hand's" % tag)
	expect(scene.tricks == real["tricks"], "%s: the practice tricks are the real hand's" % tag)
	expect(scene.hand_log["tricks"] == real["log_tricks"], "%s: the practice cards and reasons are the real hand's" % tag)
	expect(_record(scene) == real["record"], "%s: practice changes no score, bag, hand number or record" % tag)


## The running bags cross 10 in a hand: a penalty of 100 for the team, as score_hand() counts it.
func _crossed(bids: Array, tricks: Array, bags_before: Array) -> bool:
	for t in 2:
		var want := R.contract(bids, t)
		var got := R.counted_tricks(bids, tricks, t)
		var extra := 0
		if want > 0 and got >= want:
			extra += got - want
		for s in [t, t + 2]:
			if int(bids[s]) == R.NIL:
				extra += int(tricks[s])
		if int(bags_before[t]) + extra >= R.BAG_LIMIT:
			return true
	return false


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame

	# Replay does nothing while a hand is being played.
	scene.next_seed = 300
	scene.new_game()
	var during_hands: Array = scene.hands.duplicate(true)
	var during_phase: String = scene.phase
	scene.replay_deal()
	expect(not scene.practice and scene.phase == during_phase and scene.hands == during_hands, "replay does nothing during play")

	# A. A normal hand, played with the hint's bid and cards, then practised.
	var dealt: Array = scene.hands.duplicate(true)
	var script: Array = []
	_play(scene, -1, script, true)
	expect(scene.phase == "hand_end" and not scene.practice, "the first hand ends as a real hand")
	var real_a := _real(scene, dealt, script, scene.bags_before)
	_check_practice(scene, real_a, true, "A")

	# E. Practice in the middle of play survives a relaunch, and Leave practice gives the real game.
	scene.replay_deal()
	_play_until_mid(scene, 8)
	expect(scene.practice and scene.phase == "play" and scene.turn == 0, "practice is in progress before the relaunch")
	var saved_phase: String = scene.phase
	var saved_hand: Array = scene.hands[0].duplicate()
	var saved_trick: Array = scene.trick.duplicate()
	var saved_log: Dictionary = scene.hand_log.duplicate(true)
	scene.persist()
	scene.queue_free()
	await process_frame
	scene = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	expect(scene.practice, "a relaunch resumes practice")
	expect(scene.phase == saved_phase and scene.hands[0] == saved_hand and scene.trick == saved_trick, "a relaunch resumes the same practice hand")
	expect(scene.hand_log == saved_log, "a relaunch keeps the practice log")
	scene.sheets.open_menu()
	var leave := scene.sheet_layer.find_child("LeavePractice", true, false) as Button
	expect(leave != null, "the menu offers Leave practice during a practice hand")
	scene.next_seed = 500
	if leave != null:
		leave.pressed.emit()
	expect(not scene.practice, "Leave practice returns to the real game")
	expect(scene.hand_log["hands"] != real_a["log_hands"], "after Leave practice the deal is a new one")
	expect(scene.hand_no == real_a["record"]["hand_no"], "Leave practice keeps the hand number")

	# B. A Nil hand: the player bids Nil, then the hand is practised.
	scene.sheets.close_sheets()
	dealt = scene.hands.duplicate(true)
	script = []
	_play(scene, 0, script, true)
	expect(scene.bids[0] == 0, "the player bid Nil in the second hand")
	var real_b := _real(scene, dealt, script, scene.bags_before)
	_check_practice(scene, real_b, true, "B")

	# Next hand is a real deal, and it carries on from the real hands.
	scene.next_seed = 501
	scene.next_hand()
	expect(not scene.practice and scene.phase != "hand_end", "Next hand after practice is a real deal")
	expect(scene.hand_log["hands"] != real_b["log_hands"], "the next deal is not the practice deal")
	expect(scene.hand_no == real_b["record"]["hand_no"], "the next hand carries on from the real hand number")

	# C. The running bags cross 10 in the real hand: the same lines in practice.
	var found := false
	var real_c: Dictionary = {}
	for seed_try in range(600, 900):
		scene.sheets.close_sheets()
		scene.next_seed = seed_try
		scene.new_game()
		scene.bags = [8, 0]
		scene.bags_before = [8, 0]
		var dealt_c: Array = scene.hands.duplicate(true)
		var script_c: Array = []
		_play(scene, -1, script_c, true)
		if _crossed(scene.bids, scene.tricks, scene.bags_before):
			found = true
			real_c = _real(scene, dealt_c, script_c, scene.bags_before)
			break
	expect(found, "a hand in 300 seeds crosses 10 bags")
	if found:
		_check_practice(scene, real_c, false, "C")

	# D. The hand that ends the game, practised: the game is counted once and the win sheet shows.
	scene.sheets.close_sheets()
	scene.next_seed = 700
	scene.new_game()
	scene.set_length(300)
	var guard := 0
	var last_dealt: Array = []
	var last_script: Array = []
	while guard < 80:
		guard += 1
		last_dealt = scene.hands.duplicate(true)
		last_script = []
		_play(scene, -1, last_script, true)
		if R.winner(scene.scores, scene.target) >= 0:
			break
		scene.next_seed = 800 + guard
		scene.next_hand()
	expect(R.winner(scene.scores, scene.target) >= 0 and scene.phase == "hand_end", "a hand ends the game (%d hands)" % guard)
	var won := _record(scene)
	expect(won["games"] == 1, "the won game is counted once before practice")
	expect(won["won"] == (1 if R.winner(scene.scores, scene.target) == 0 else 0), "the game's win is counted for the right side")
	var real_d := _real(scene, last_dealt, last_script, scene.bags_before)
	_check_practice(scene, real_d, false, "D")
	expect(_record(scene) == won, "practice of the game-ending hand changes no record")
	scene.next_hand()
	expect(scene.phase == "finished", "after the practice of the game-ending hand the game is finished")
	expect(scene.sheets.page == "win", "the win sheet shows after the practice of the game-ending hand")
	expect(_record(scene) == won, "the game is still counted once")

	# F. set_length: a game past the new length is not cut short; the change waits for the next game.
	scene.sheets.close_sheets()
	scene.next_seed = 701
	scene.new_game()
	scene.set_length(500)
	expect(scene.target == 500 and scene.chosen_length() == 500, "a new game of 500 points")
	scene.scores = [310, 100]
	scene.set_length(300)
	expect(scene.target == 500, "a game past 300 is not cut short")
	expect(scene.next_target == 300 and scene.chosen_length() == 300, "the shorter game is chosen for the next game")
	expect(R.winner(scene.scores, scene.target) == -1, "the game past 300 goes on")
	scene.new_game()
	expect(scene.target == 300 and scene.next_target == 0 and scene.chosen_length() == 300, "the next game is the shorter one")
	scene.set_length(123)
	expect(scene.target == 300 and scene.next_target == 0, "a length that is not offered changes nothing")
	scene.set_length(500)
	expect(scene.target == 500 and scene.chosen_length() == 500, "a game at the start takes the new length at once")
	scene.scores = [320, 100]
	scene.target = 300
	scene.set_length(500)
	expect(scene.target == 300 and scene.next_target == 500 and scene.chosen_length() == 500, "a game past 300 keeps its length")

	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("test_practice checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
