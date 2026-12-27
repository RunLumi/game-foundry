extends SceneTree
## "See how it was played" on the real scene: 40 whole hands with fixed seeds, each checked in its
## hand log; every page of the review opened and checked; damaged logs refused by HandLog.valid().
const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const HANDS := 40
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: review watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://euchre_v1.json", "user://euchre_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.turn == 0 and scene.phase in ["call1", "call2"]:
			scene.hint()
			if scene.hint_call is String and scene.hint_call == "order":
				scene.order_up()
			elif scene.hint_call is int:
				scene.name_suit(scene.hint_call)
			elif scene.stuck():
				scene.name_suit((R.suit(scene.up) + 1) % 4)
			else:
				scene.pass_call()
		elif scene.phase == "discard":
			scene.hint()
			scene.tap_card(scene.hint_card)
			scene.tap_card(scene.hint_card)
		elif scene.phase == "play" and scene.turn == 0:
			scene.hint()
			scene.tap_card(scene.hint_card)
			scene.tap_card(scene.hint_card)
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 300, "a hand finishes")


## The hand log of a finished hand: who played what, and why.
func _check_log(scene: Node, tag: String) -> void:
	var log: Dictionary = scene.hand_log
	expect(not log.is_empty(), "%s: the finished hand has a log" % tag)
	if log.is_empty():
		return
	var tricks: Array = log["tricks"]
	expect(tricks.size() == 5, "%s: five tricks in the log (%d)" % [tag, tricks.size()])
	var won := [0, 0, 0, 0]
	for t in tricks:
		won[int(t["winner"])] += 1
	for s in 4:
		expect(won[s] == int(scene.tricks[s]), "%s: seat %d won %d tricks in the log, %d in the game" % [tag, s, won[s], scene.tricks[s]])
	var up: int = log["kitty"][0]
	var dealer: int = log["dealer"]
	for t in tricks:
		expect(t["cards"].size() == R.players_in(scene.alone_seat), "%s: a trick has one card per player in" % tag)
		for i in t["cards"].size():
			var seat: int = t["seats"][i]
			var c: int = t["cards"][i]
			var dealt: Array = log["hands"][seat]
			expect(c in dealt or (seat == dealer and c == up), "%s: seat %d played a card it was dealt" % [tag, seat])
			var code: String = t["why"][i]
			if seat == 0:
				expect(code == "", "%s: your own card has no reason" % tag)
			else:
				expect(code != "" and HandLog.WHY.has(code), "%s: seat %d has a known reason (%s)" % [tag, seat, code])
	var last_call = null
	for c in log["calls"]:
		if int(c[1]) >= 0:
			last_call = c
	expect(last_call != null, "%s: a suit was named" % tag)
	if last_call != null:
		expect(int(last_call[0]) == scene.maker and int(last_call[1]) == scene.trump and (int(last_call[2]) == 1) == (scene.alone_seat >= 0),
			"%s: the last call is the maker, trump and alone" % tag)


func _card_count(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Button", true, false):
		if c is CardFace:
			n += 1
	return n


## Every page of the review: its title, its buttons, its cards, and Back.
func _check_pages(scene: Node, tag: String) -> void:
	var last: int = scene.hand_log["tricks"].size()
	for at in range(0, last + 1):
		scene.sheets.open_review(at)
		expect(scene.sheets.page == "review", "%s: page %d opens the review" % [tag, at])
		var sheet: Node = scene.sheet_layer.find_child("ReviewSheet", true, false)
		expect(sheet != null, "%s: page %d has a review sheet" % [tag, at])
		if sheet == null:
			continue
		var title: String = (sheet.get_child(0) as Label).text
		var want_title := "The deal" if at == 0 else "Trick %d of %d" % [at, last]
		expect(title == want_title, "%s: page %d is titled \"%s\" (\"%s\")" % [tag, at, want_title, title])
		var before: Button = sheet.find_child("ReviewBefore", true, false)
		var after: Button = sheet.find_child("ReviewAfter", true, false)
		expect(before != null and after != null, "%s: page %d has Before and After" % [tag, at])
		if before != null and after != null:
			expect(before.disabled == (at == 0), "%s: Before is disabled only on page 0" % tag)
			expect(after.disabled == (at == last), "%s: After is disabled only on the last page" % tag)
		var shown := _card_count(sheet)
		var want_cards := 21 if at == 0 else int(scene.hand_log["tricks"][at - 1]["cards"].size())
		expect(shown == want_cards, "%s: page %d shows %d cards (%d)" % [tag, at, want_cards, shown])
	scene.sheets.open_review(0)
	scene.sheets.back()
	expect(scene.sheets.page == "hand", "%s: Back from the review returns to the hand sheet" % tag)
	scene.sheets.close_sheets()


func _damaged_cases() -> Array:
	return [
		func(v: Dictionary) -> void: v.erase("hands"),
		func(v: Dictionary) -> void: v["hands"].pop_back(),
		func(v: Dictionary) -> void: v["hands"][1][0] = v["hands"][0][0],
		func(v: Dictionary) -> void: v["hands"][0][0] = 24,
		func(v: Dictionary) -> void: v["tricks"][0]["seats"][0] = 4,
		func(v: Dictionary) -> void: v["tricks"][0]["winner"] = 4,
		func(v: Dictionary) -> void: v["tricks"][0]["why"][0] = "magic",
		func(v: Dictionary) -> void: v["dealer"] = "2",
		func(v: Dictionary) -> void: v["kitty"].pop_back(),
		func(v: Dictionary) -> void: v["tricks"].append(v["tricks"][0]),
		func(v: Dictionary) -> void: v["dealer"] = 4,
		func(v: Dictionary) -> void: v["calls"] = [[-1, 0, 0]],
		func(v: Dictionary) -> void: v["hands"] = "abc",
	]


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame

	# During play the review does nothing.
	scene.next_seed = 900
	scene.new_game()
	expect(scene.phase != "hand_end", "a new hand is under way")
	scene.sheets.open_review(0)
	expect(scene.sheets.page == "" and not scene.sheets.is_open(), "the review does not open during play")
	expect(scene.sheet_layer.get_child_count() == 0, "no sheet is drawn during play")

	var pages_checked := false
	var sample_log: Dictionary = {}
	for i in HANDS:
		scene.sheets.close_sheets()
		scene.next_seed = 1000 + i
		scene.new_game()
		_play_hand(scene)
		expect(scene.phase == "hand_end", "hand %d ends" % i)
		_check_log(scene, "hand %d" % i)
		if not pages_checked and scene.phase == "hand_end":
			_check_pages(scene, "hand %d" % i)
			pages_checked = true
		if sample_log.is_empty():
			sample_log = scene.hand_log.duplicate(true)

	# The log survives a save as JSON.
	var log: Dictionary = scene.hand_log
	var good: Dictionary = JSON.parse_string(JSON.stringify(log))
	var clean: Dictionary = HandLog.valid(log)
	expect(not clean.is_empty(), "the finished hand's log is valid")
	expect(HandLog.valid(good) == clean, "the log is the same after a JSON round trip")
	expect(HandLog.valid(null).is_empty() and HandLog.valid({}).is_empty(), "no log, or an empty one, is refused")

	var cases := _damaged_cases()
	for i in cases.size():
		var v: Dictionary = good.duplicate(true)
		cases[i].call(v)
		expect(HandLog.valid(v).is_empty(), "damaged log %d is refused" % i)
	expect(HandLog.valid(sample_log).size() > 0, "an earlier hand's log is valid too")

	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
