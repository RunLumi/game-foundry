extends SceneTree
## Mexican Train on the real scene: the first tile, a draw, a pass, a choice between two trains,
## a tile that fits nothing, undo and save with the computers' replies, random play with undo and
## saves, hints, sorting, a whole five-round game with its totals, 2-4 players and a damaged save.
const R = preload("res://scripts/rules.gd")
const T = preload("res://scripts/train_rules.gd")
const TrainAI = preload("res://scripts/train_ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("train scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://dominoes_v1.json", "user://dominoes_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Starts a new Mexican Train game with fixed players and seed, from the real scene's own methods.
func _new_train(scene: Node, players: int, seed_no: int) -> void:
	if not scene.is_train():
		scene.set_mode("train")
	scene.train.leave()
	scene.train.players = players
	scene.train.seed_no = seed_no
	scene.train.st = {}
	scene.train.new_game()


## Plays on, through the game's own methods, until the wanted moment is on the table. Returns
## true when that moment came; the computers play out their turns inside each step.
func _seek(scene: Node, want: String) -> bool:
	var tr = scene.train
	for step in 120:
		if tr.st["phase"] == "over" or not tr.my_turn():
			return false
		if want == "play" and not T.legal_plays(tr.st, 0).is_empty():
			return true
		if want == "draw" and tr.can_draw_now():
			return true
		if want == "pass" and tr.can_pass_now():
			return true
		if want == "choice":
			for t in tr.playable():
				if T.trains_for(tr.st, 0, t).size() > 1:
					return true
		if tr.can_draw_now():
			tr.tap_boneyard()
			continue
		if tr.can_pass_now():
			tr.pass_turn()
			continue
		var lp: Array = T.legal_plays(tr.st, 0)
		if lp.is_empty():
			return false
		var p: Dictionary = lp[0]
		tr.tap_tile(p["tile"])
		if tr.sel >= 0:
			tr.tap_train(p["train"])
	return false


## Finishes the round in progress, one of your turns at a time.
func _finish_round(scene: Node) -> void:
	var guard := 0
	while scene.train.st["phase"] == "play" and guard < 3000:
		guard += 1
		scene.qa_play_moves(1)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(4)
	scene.set_mode("train")
	await _settle(2)
	var tr = scene.train
	expect(scene.is_train() and scene.mode == "train" and tr.st["players"] == 3, "set_mode(\"train\") opens a three-player Mexican Train game")
	expect(tr.st["hub"] == 9 and tr.round_no() == 1 and (tr.st["hands"][0] as Array).size() == 11, "round 1 is on the double nine with 11 tiles each")
	expect(tr.st["turn"] == 0 and tr.my_turn(), "you lead round 1")
	expect(scene.board.root.visible == false and scene.train.board.root.visible, "the Mexican Train table is the one on screen")

	# A tile that fits nothing changes nothing and says why.
	var unfit := -1
	for t in tr.st["hands"][0]:
		if not t in tr.playable():
			unfit = t
			break
	if unfit >= 0:
		var k_unfit := T.key(tr.st)
		tr.tap_tile(unfit)
		expect(T.key(tr.st) == k_unfit and tr.warn != "", "a tile that fits no train changes nothing: %s" % tr.warn)
		expect(scene.status.text == tr.warn, "the status line gives the same reason")
	else:
		expect(false, "round 1: a hand with a tile that fits nothing (seed 1)")

	# A choice between two trains: tap selects, tap again lets go, a train plays.
	expect(_seek(scene, "choice"), "a tile that fits two trains comes up in a game")
	var pick := -1
	for t in tr.playable():
		if T.trains_for(tr.st, 0, t).size() > 1:
			pick = t
			break
	var before_choice := T.key(tr.st)
	tr.tap_tile(pick)
	expect(tr.sel == pick and tr.selected_trains().size() == 2 and T.key(tr.st) == before_choice, "a tile that fits two trains is chosen, not played")
	tr.tap_tile(pick)
	expect(tr.sel < 0 and T.key(tr.st) == before_choice, "tapping the chosen tile again lets go")
	tr.tap_tile(pick)
	var trains_ok: Array = T.trains_for(tr.st, 0, pick)
	scene.train.tap_train(trains_ok[0])
	expect((tr.st["trains"][trains_ok[0]] as Array).size() >= 1 and not pick in tr.st["hands"][0], "the tile goes on the train you chose")
	expect(tr.st["turn"] == 0 or tr.st["phase"] == "over", "and the computers have replied")

	# Undo takes back your play and the computers' replies: the exact table before.
	var k_before := T.key(scene.train.st)
	# Find a fresh turn of yours to undo.
	expect(_seek(scene, "play"), "a turn of yours with a play to undo")
	k_before = T.key(tr.st)
	var plays := T.legal_plays(tr.st, 0)
	if not plays.is_empty():
		var lp: Dictionary = plays[0]
		tr.tap_tile(lp["tile"])
		if tr.sel >= 0:
			tr.tap_train(lp["train"])
		expect(tr.can_undo(), "undo is offered after a play")
		var n_stack: int = tr.undo_stack.size()
		scene.undo()
		expect(T.key(tr.st) == k_before and tr.undo_stack.size() == n_stack - 1, "undo returns the exact table, computers' replies included")
	else:
		expect(false, "a legal play to undo was available")

	# A draw and a pass.
	expect(_seek(scene, "draw"), "a turn comes up where you must draw")
	var hand_n: int = (tr.st["hands"][0] as Array).size()
	var k_draw := T.key(tr.st)
	tr.tap_boneyard()
	expect((tr.st["hands"][0] as Array).size() == hand_n + 1 and tr.st["drew"] == true, "drawing gives one tile")
	scene.undo()
	expect(T.key(tr.st) == k_draw, "undo takes the draw back exactly")
	expect(_seek(scene, "pass"), "a turn comes up where you must pass")
	var open_before: bool = tr.st["open"][0]
	scene.key_btn.pressed.emit()
	expect(tr.st["open"][0] == true or tr.st["phase"] == "over", "passing opens your train (%s before)" % str(open_before))

	# Hints: the hint lights a legal tile and train and says why; following hints alone finishes a round.
	_clean()
	await _settle(2)
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(3)
	_new_train(scene, 3, 4)
	tr = scene.train
	var hint_guard := 0
	var hint_ok := true
	while tr.st["phase"] == "play" and hint_guard < 400:
		hint_guard += 1
		if not tr.my_turn():
			hint_ok = false
			break
		scene.hint()
		if tr.hint_kind == "play":
			var ht: int = tr.hint_tile
			var htr: int = tr.hint_train
			hint_ok = hint_ok and ht in tr.playable() and htr in T.trains_for(tr.st, 0, ht) and tr.why != ""
			tr.tap_tile(ht)
			if tr.sel >= 0:
				tr.tap_train(htr)
		elif tr.hint_kind == "draw":
			hint_ok = hint_ok and tr.can_draw_now() and tr.why.to_lower().contains("draw")
			tr.tap_boneyard()
		elif tr.hint_kind == "pass":
			hint_ok = hint_ok and tr.can_pass_now()
			tr.pass_turn()
		else:
			hint_ok = false
			break
	expect(hint_ok, "every hint is a legal move with a reason")
	expect(tr.st["phase"] == "over", "following hints alone finishes a round (%d steps)" % hint_guard)
	expect(tr.why != "" or tr.hint_kind == "", "the last hint keeps its reason")

	# Sorting keeps the same tiles and puts the first ones in a chain from your end.
	_new_train(scene, 3, 6)
	tr = scene.train
	await _settle(1)
	var hand: Array = (tr.st["hands"][0] as Array).duplicate()
	var order_before: Array = tr.hand_order()
	scene.train.toggle_sort()
	var order: Array = tr.hand_order()
	var a := order.duplicate()
	a.sort()
	var b := hand.duplicate()
	b.sort()
	expect(tr.sorted and a == b and order_before.size() == hand.size(), "sorting keeps the same tiles")
	var at := T.end_of(tr.st, 0)
	var chain_ok := true
	for i in tr.plan.size():
		var t: int = order[i]
		chain_ok = chain_ok and T.has(t, at)
		at = T.other(t, at)
	expect(chain_ok, "the first tiles of the sorted hand form a chain from your end")
	scene.train.toggle_sort()

	# Random play: play, draw, pass, undo and save with a new scene in between. Undo must always
	# restore the table as it was before your last turn.
	_clean()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(3)
	_new_train(scene, 3, 9)
	tr = scene.train
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var mirror: Array = []
	var random_ok := true
	var reopened := 0
	for i in 200:
		tr = scene.train
		if tr.st["phase"] == "over":
			mirror.clear()
			scene.key_btn.pressed.emit()
			continue
		if not tr.my_turn():
			random_ok = false
			break
		var roll := rng.randi() % 10
		if roll <= 4:
			var pl: Array = T.legal_plays(tr.st, 0)
			if not pl.is_empty():
				var p: Dictionary = pl[rng.randi() % pl.size()]
				mirror.append(T.key(tr.st))
				tr.tap_tile(p["tile"])
				if tr.sel >= 0:
					tr.tap_train(p["train"])
		elif roll == 5:
			if tr.can_draw_now():
				mirror.append(T.key(tr.st))
				tr.tap_boneyard()
		elif roll == 6:
			if tr.can_pass_now():
				mirror.append(T.key(tr.st))
				tr.pass_turn()
		elif roll <= 8:
			if tr.can_undo():
				var want: String = mirror.pop_back()
				scene.undo()
				random_ok = random_ok and T.key(tr.st) == want
			else:
				random_ok = random_ok and mirror.is_empty()
		else:
			var key_now := T.key(tr.st)
			var n_undo: int = tr.undo_stack.size()
			scene.persist()
			scene.queue_free()
			await _settle(2)
			scene = _fresh()
			await _settle(3)
			tr = scene.train
			reopened += 1
			random_ok = random_ok and scene.is_train() and T.key(tr.st) == key_now and tr.undo_stack.size() == n_undo
		while mirror.size() > 30:
			mirror.pop_front()
		random_ok = random_ok and T.valid(tr.st)
		if not random_ok:
			push_error("FAIL: random play broke at step %d" % i)
			break
	expect(random_ok, "200 random actions with undo and saves always restore the same table and a valid state")
	expect(reopened >= 5, "the random run saved and reopened at least five times (%d)" % reopened)

	# A whole five-round game, with totals equal to the pips left in each round.
	_clean()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(3)
	_new_train(scene, 3, 11)
	tr = scene.train
	var gp0: int = scene.games_played
	var rp0: int = scene.rounds_played
	var sums := [0, 0, 0]
	var rounds := 0
	var guard := 0
	while rounds < 5 and guard < 6000:
		guard += 1
		if tr.st["phase"] == "over":
			rounds += 1
			var pips: Array = tr.st["result"]["pips"]
			for i in 3:
				sums[i] += int(pips[i])
			expect(tr.totals == sums, "round %d: totals are the pips left so far (%s vs %s)" % [rounds, str(tr.totals), str(sums)])
			scene.key_btn.pressed.emit()
			continue
		scene.qa_play_moves(1)
	expect(rounds == 5, "a whole five-round game ends (%d rounds)" % rounds)
	expect(scene.games_played == gp0 + 1 and scene.rounds_played == rp0 + 5, "games_played rises by 1 and rounds_played by 5 (%d, %d)" % [scene.games_played - gp0, scene.rounds_played - rp0])
	expect(tr.round_no() == 1 and tr.totals == [0, 0, 0], "after the last round a new game starts with zero totals")

	# A finished round reopened from the save is not counted twice.
	_finish_round(scene)
	var rp1: int = scene.rounds_played
	var tot1: Array = tr.totals.duplicate()
	var key_over := T.key(tr.st)
	scene.persist()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(4)
	tr = scene.train
	expect(scene.rounds_played == rp1 and tr.totals == tot1 and T.key(tr.st) == key_over and tr.st["phase"] == "over", "a finished round reopened from the save is not counted twice")
	expect(tr.st["result"].get("counted", false) == true, "the reopened round keeps its counted mark")

	# 2, 3 and 4 players all work.
	for n in [2, 3, 4]:
		scene.train.players = n
		scene.train.new_game()
		tr = scene.train
		expect(tr.st["players"] == n and (tr.st["hands"] as Array).size() == n and tr.totals.size() == n, "%d players: the deal and the totals have %d seats" % [n, n])
		_finish_round(scene)
		expect(tr.st["phase"] == "over" and T.valid(tr.st) and tr.totals.size() == n, "%d players: a round plays to the end" % n)

	# A damaged train part starts a fresh game and never touches the draw game.
	var draw_state: Dictionary = R.deal(3, "draw")
	var good: Dictionary = T.deal(1, 1, 3)
	var variants := {
		"text": "oops",
		"hub": _with(good, func(s: Dictionary) -> void: s["hub"] = 12),
		"totals": _with(good, func(_s: Dictionary) -> void: pass, [0, 0]),
		"hands": _with(good, func(s: Dictionary) -> void: s["hands"] = [[1], [2]]),
		"over": _with(good, func(s: Dictionary) -> void: s["phase"] = "over"),
		"round": _with(good, func(s: Dictionary) -> void: s["round"] = 9),
		"duplicate": _with(good, func(s: Dictionary) -> void: (s["boneyard"] as Array).append((s["hands"][0] as Array)[0])),
	}
	for label in variants:
		_clean()
		var v: Variant = variants[label]
		var train_part: Variant = v if v is String else {"state": v["state"], "totals": v["totals"], "players": 3, "length": 5, "seed": 1, "sorted": false, "coach": 3, "undo": []}
		_write_save("draw", draw_state, train_part)
		scene.queue_free()
		await _settle(2)
		scene = _fresh()
		await _settle(3)
		expect(not scene.is_train() and R.key(scene.st) == R.key(R.normalised(draw_state)), "damaged train part (%s): the draw game is unchanged" % label)
		scene.set_mode("train")
		await _settle(2)
		tr = scene.train
		expect(scene.is_train() and T.valid(tr.st) and tr.round_no() == 1 and tr.totals == [0, 0, 0], "damaged train part (%s): a fresh train game starts" % label)
		scene.set_mode("draw")
		expect(R.key(scene.st) == R.key(R.normalised(draw_state)), "damaged train part (%s): going back leaves the draw game as it was" % label)
	_clean()
	scene.queue_free()
	await _settle(2)
	print("test_train_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A copy of a train state with one change; the totals may be given instead of the state's own.
func _with(good: Dictionary, change: Callable, totals: Array = [0, 0, 0]) -> Dictionary:
	var s: Dictionary = good.duplicate(true)
	change.call(s)
	return {"state": s, "totals": totals}


## Writes a save file with the draw game and a train part by hand.
func _write_save(mode: String, draw_state: Dictionary, train_part: Variant) -> void:
	var st := draw_state.duplicate(true)
	st["mode"] = mode
	var text := JSON.stringify({"version": 1, "state": {"round_no": 3, "scores": [0, 0], "coach": 3, "mode": mode,
		"games_played": 0, "games_won": 0, "rounds_played": 0, "rounds_won": 0, "opp_level": "relaxed", "lang": "",
		"game": {"state": st, "undo": []}, "train": train_part}})
	var f := FileAccess.open("user://dominoes_v1.json", FileAccess.WRITE)
	f.store_string(text)
	f.close()
