extends SceneTree
## A save written by 1.0.2 (no next_target, practice, bags_before or log in the hand; the "lang"
## key is written in one variant and left out in the other) resumes the same hand in the bidding,
## the play and the trick phase, plays it to its end without error, offers no review for that hand,
## and the next hand has one. Damaged values fall back safely.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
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
		push_error("FAIL: old save watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The hand as 1.0.2 wrote it, from the deal of seed 77 with dealer 0. "bid": nothing bid yet;
## "play": two tricks taken and two cards on the table; "trick": two tricks taken and a full trick.
func _saved_hand(phase: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var d := R.deck()
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var dealer := 0
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[(dealer + 1 + i) % 4].append(d[i])
	var leader := R.next_seat(dealer)
	var turn := leader
	var bids: Array = [-1, -1, -1, -1]
	var tricks: Array = [0, 0, 0, 0]
	var seen: Array = []
	var voids: Array = [[], [], [], []]
	var broken := false
	var trick: Array = []
	if phase != "bid":
		bids = [2, 3, 4, 2]
		var partial := 4 if phase == "trick" else 2
		var done := 0
		while not (done == 2 and trick.size() == partial):
			var seat := turn
			var pick: Dictionary = AI.choose({"hand": hands[seat], "seat": seat, "trick": trick.duplicate(),
				"leader": leader, "bids": bids, "tricks": tricks, "broken": broken,
				"seen": seen.duplicate(), "voids": voids})
			var c: int = pick["card"]
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
				voids[seat].append(R.suit(trick[0]))
			if R.suit(c) == R.SPADE:
				broken = true
			hands[seat].erase(c)
			trick.append(c)
			seen.append(c)
			if trick.size() == 4 and done < 2:
				var w := R.seat_of(leader, R.winning_index(trick))
				tricks[w] += 1
				done += 1
				leader = w
				trick = []
				turn = w
			else:
				turn = R.next_seat(seat)
		if phase == "trick":
			turn = (leader + 3) % 4
	return {"hands": hands, "bids": bids, "tricks": tricks, "trick": trick, "last_trick": {},
		"leader": leader, "turn": turn, "broken": broken, "seen": seen, "voids": voids, "phase": phase}


func _write(hand: Variant, with_lang: bool, extra: Dictionary = {}) -> void:
	var state := {"scores": [0, 0], "bags": [0, 0], "dealer": 0, "hand_no": 1, "target": 500, "coach": 3,
		"reduced_motion": false, "four_colour": false, "games_played": 0, "games_won": 0,
		"best_hand": 0, "nils_made": 0, "game_recorded": false, "hand": hand}
	if with_lang:
		state["lang"] = ""
	for k in extra:
		state[k] = extra[k]
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)  # computer turns wait on the timer until the test has looked at the hand
	return scene


## Plays the hand out at once: the player bids and plays the hint, computer turns run.
func _finish(scene: Node, tag: String) -> void:
	scene.step_timer.stop()
	scene.instant = true
	scene._pump()
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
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
	expect(guard < 300, "%s: the hand plays to its end" % tag)


func _resume(phase: String, with_lang: bool) -> void:
	var tag := "%s%s" % [phase, " with lang" if with_lang else ""]
	_clean()
	var saved := _saved_hand(phase)
	_write(saved, with_lang)
	var scene := _scene()
	await process_frame
	expect(scene.phase == phase, "%s: the 1.0.2 hand resumes in the same phase" % tag)
	expect(scene.hands == saved["hands"], "%s: the same four hands come back" % tag)
	expect(scene.trick == saved["trick"] and scene.leader == saved["leader"] and scene.turn == saved["turn"], "%s: the same trick, leader and turn" % tag)
	expect(scene.tricks == saved["tricks"] and scene.bids == saved["bids"], "%s: the same bids and tricks" % tag)
	expect(not scene.practice and scene.hand_log.is_empty(), "%s: the old hand is not practice and has no invented log" % tag)
	_finish(scene, tag)
	expect(scene.phase == "hand_end", "%s: the old hand ends" % tag)
	expect(scene.sheet_layer.find_child("ReviewButton", true, false) == null, "%s: the finished old hand shows no review button" % tag)
	scene.sheets.close_sheets()
	scene.sheets.open_review(0)
	expect(scene.sheets.page == "", "%s: no review opens for the old hand" % tag)
	# The next hand is a real one and has a review.
	scene.next_hand()
	expect(scene.hand_no == 2, "%s: the next hand is hand 2" % tag)
	_finish(scene, tag + " next")
	expect(scene.hand_log.size() > 0 and scene.hand_log["tricks"].size() == 13, "%s: the next hand has its log" % tag)
	scene.sheets.close_sheets()
	scene.sheets.open_review(0)
	expect(scene.sheets.page == "review", "%s: the next hand offers its review" % tag)
	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()


## Damaged values: each is refused or set aside, and the game still starts.
func _damaged() -> void:
	_clean()
	var broken_hand := _saved_hand("play")
	broken_hand["hands"][1][0] = broken_hand["hands"][0][0]
	var phase_ok := _saved_hand("play")
	# A. Bad scalars and a bad hand: a fresh, complete deal.
	_write({"phase": "weird", "hands": "x"}, false, {"scores": "x", "bags": [-1, 20], "dealer": 9,
		"hand_no": 99999, "target": 123, "next_target": 7, "coach": "a", "lang": "zz",
		"games_played": -4, "games_won": 9, "best_hand": "x", "nils_made": -1,
		"game_recorded": "yes", "reduced_motion": "yes"})
	var scene := _scene()
	await process_frame
	expect(scene.phase == "bid", "damaged values: a fresh hand is bid")
	var all := {}
	for s in 4:
		for c in scene.hands[s]:
			all[c] = true
	expect(all.size() == 52 and scene.hands[0].size() + scene.hands[1].size() + scene.hands[2].size() + scene.hands[3].size() == 52, "damaged values: a complete deal")
	expect(scene.scores == [0, 0] and scene.bags == [0, 0], "damaged values: scores and bags fall back to zero")
	expect(scene.target == 500 and scene.next_target == 0, "damaged values: an unknown length falls back to 500")
	expect(scene.hand_no == 1 and scene.games_played == 0 and scene.games_won == 0, "damaged values: counts fall back")
	expect(scene.best_hand == 0 and scene.nils_made == 0 and not scene.game_recorded, "damaged values: records fall back")
	expect(scene.lang == "", "damaged values: an unknown language follows the device")
	expect(scene.dealer >= 0 and scene.dealer <= 3, "damaged values: the dealer is a seat")
	scene.queue_free()
	await process_frame
	# B. A correct play hand with a damaged log: the hand resumes and the log is set aside.
	_clean()
	var bad_log := _saved_hand("play")
	var log := {"hands": bad_log["hands"].duplicate(true), "bids": bad_log["bids"].duplicate(), "dealer": 0, "tricks": [], "why": []}
	log["hands"][0][0] = 99
	bad_log["practice"] = "yes"
	bad_log["bags_before"] = [1]
	bad_log["log"] = log
	_write(bad_log, false)
	scene = _scene()
	await process_frame
	expect(scene.phase == "play" and scene.hands == bad_log["hands"], "a damaged log: the hand still resumes")
	expect(scene.hand_log.is_empty() and not scene.practice, "a damaged log is set aside; a damaged practice flag is not practice")
	scene.queue_free()
	await process_frame
	# C. The same hand with a sound log keeps the log.
	_clean()
	# A log holds the dealt hands, so this one is taken from a hand still in the bidding.
	var fresh := _saved_hand("bid")
	var good_log := {"hands": fresh["hands"].duplicate(true), "bids": [], "dealer": 0, "tricks": [], "why": []}
	fresh["log"] = good_log
	_write(fresh, false)
	scene = _scene()
	await process_frame
	expect(scene.phase == "bid" and not scene.hand_log.is_empty(), "a sound log is kept with the hand")
	scene.queue_free()
	await process_frame
	_clean()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	for ph in ["bid", "play", "trick"]:
		for lg in [false, true]:
			await _resume(ph, lg)
	await _damaged()
	_clean()
	print("test_old_save checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
