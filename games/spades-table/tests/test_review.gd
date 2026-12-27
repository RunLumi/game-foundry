extends SceneTree
## "See how it was played" on the real scene: 40 whole hands with fixed seeds, each checked in its
## hand log; every page of the review opened and checked; Before, After and Back pressed; damaged
## logs refused by HandLog.valid().
const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const SAVE := "user://spades_v1.json"
const HANDS := 40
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
		push_error("FAIL: review watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Plays the hand to its end: the player bids and plays the hint, the computer plays itself.
func _play_hand(scene: Node) -> void:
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
	expect(guard < 300, "a hand finishes")


## The hand log of a finished hand: who won each trick, the bids, and who played what, with a
## reason for every computer card and none for yours.
func _check_log(scene: Node, tag: String) -> void:
	var log: Dictionary = scene.hand_log
	expect(not log.is_empty(), "%s: the finished hand has a log" % tag)
	if log.is_empty():
		return
	var tricks: Array = log["tricks"]
	expect(tricks.size() == 13, "%s: thirteen tricks in the log (%d)" % [tag, tricks.size()])
	expect(log["bids"] == scene.bids, "%s: the bids in the log are the bids of the hand" % tag)
	var taken := [0, 0, 0, 0]
	var played := [[], [], [], []]
	for t in tricks:
		var w: int = t["winner"]
		expect(w == R.seat_of(t["leader"], R.winning_index(t["cards"])), "%s: the winner of a trick takes it" % tag)
		taken[w] += 1
		for i in 4:
			var seat := R.seat_of(t["leader"], i)
			played[seat].append(t["cards"][i])
			var code: String = t["why"][i]
			if seat == 0:
				expect(code == "", "%s: your own card has no reason" % tag)
			else:
				expect(code != "" and HandLog.WHY.has(code), "%s: seat %d has a known reason (%s)" % [tag, seat, code])
	for s in 4:
		expect(taken[s] == int(scene.tricks[s]), "%s: seat %d's tricks in the log equal the hand's (%d, %d)" % [tag, s, taken[s], scene.tricks[s]])
		var want: Array = log["hands"][s].duplicate()
		var got: Array = played[s].duplicate()
		want.sort()
		got.sort()
		expect(got == want, "%s: seat %d played the cards it was dealt" % [tag, s])


func _card_count(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Button", true, false):
		if c is CardFace:
			n += 1
	return n


func _sheet(scene: Node) -> Node:
	return scene.sheet_layer.find_child("ReviewSheet", true, false)


func _title(scene: Node) -> String:
	var sheet := _sheet(scene)
	return (sheet.get_child(0) as Label).text if sheet != null else ""


## Presses a review button by its name, if it is there and enabled.
func _press(scene: Node, name: String) -> void:
	var b := scene.sheet_layer.find_child(name, true, false) as Button
	expect(b != null and not b.disabled, "the review has an enabled %s button" % name)
	if b != null and not b.disabled:
		b.pressed.emit()


## Every page: its title, Before and After, its cards, and Back.
func _check_pages(scene: Node, tag: String) -> void:
	var last: int = scene.hand_log["tricks"].size()
	for at in range(0, last + 1):
		scene.sheets.open_review(at)
		expect(scene.sheets.page == "review", "%s: page %d opens the review" % [tag, at])
		var sheet := _sheet(scene)
		expect(sheet != null, "%s: page %d has a review sheet" % [tag, at])
		if sheet == null:
			continue
		var want_title := "The deal" if at == 0 else "Trick %d of %d" % [at, last]
		expect(_title(scene) == want_title, "%s: page %d is titled \"%s\" (\"%s\")" % [tag, at, want_title, _title(scene)])
		var before: Button = sheet.find_child("ReviewBefore", true, false)
		var after: Button = sheet.find_child("ReviewAfter", true, false)
		expect(before != null and after != null, "%s: page %d has Before and After" % [tag, at])
		if before != null and after != null:
			expect(before.disabled == (at == 0), "%s: Before is disabled only on page 0" % tag)
			expect(after.disabled == (at == last), "%s: After is disabled only on the last page" % tag)
		var shown := _card_count(sheet)
		var want_cards := 52 if at == 0 else int(scene.hand_log["tricks"][at - 1]["cards"].size())
		expect(shown == want_cards, "%s: page %d shows %d cards (%d)" % [tag, at, want_cards, shown])
	# Back from the last page returns to the hand's score.
	scene.sheets.open_review(last)
	var sheet := _sheet(scene)
	var back: Button = sheet.get_child(sheet.get_child_count() - 1) as Button if sheet != null else null
	expect(back != null, "%s: the review ends with a Back button" % tag)
	if back != null:
		back.pressed.emit()
	expect(scene.sheets.page == "hand", "%s: Back from the review returns to the hand's score" % tag)
	scene.sheets.close_sheets()


## Before and After move one page at a time, and stop at the ends.
func _check_nav(scene: Node, tag: String) -> void:
	scene.sheets.open_review(0)
	var last: int = scene.hand_log["tricks"].size()
	_press(scene, "ReviewAfter")
	expect(_title(scene) == "Trick 1 of %d" % last, "%s: After goes to trick 1 (\"%s\")" % [tag, _title(scene)])
	_press(scene, "ReviewAfter")
	expect(_title(scene) == "Trick 2 of %d" % last, "%s: After goes to trick 2" % tag)
	_press(scene, "ReviewBefore")
	expect(_title(scene) == "Trick 1 of %d" % last, "%s: Before goes back to trick 1" % tag)
	_press(scene, "ReviewBefore")
	expect(_title(scene) == "The deal", "%s: Before goes back to the deal" % tag)
	scene.sheets.close_sheets()


func _damaged_cases() -> Array:
	return [
		func(v: Dictionary) -> void: v.erase("hands"),
		func(v: Dictionary) -> void: v["hands"].pop_back(),
		func(v: Dictionary) -> void: v["hands"][1][0] = v["hands"][0][0],
		func(v: Dictionary) -> void: v["hands"][0][0] = 60,
		func(v: Dictionary) -> void: v["hands"][0][0] = 1.5,
		func(v: Dictionary) -> void: v["hands"][0].append(v["hands"][1][0]),
		func(v: Dictionary) -> void: v["hands"][0].pop_back(),
		func(v: Dictionary) -> void: v["hands"][0][0] = v["hands"][0][1],
		func(v: Dictionary) -> void: v["hands"] = "abc",
		func(v: Dictionary) -> void: v["bids"][0] = 14,
		func(v: Dictionary) -> void: v["bids"][0] = -1,
		func(v: Dictionary) -> void: v["bids"].pop_back(),
		func(v: Dictionary) -> void: v["bids"] = "1234",
		func(v: Dictionary) -> void: v.erase("bids"),
		func(v: Dictionary) -> void: v["dealer"] = 4,
		func(v: Dictionary) -> void: v["dealer"] = 1.5,
		func(v: Dictionary) -> void: v.erase("dealer"),
		func(v: Dictionary) -> void: v["why"] = ["magic"],
		func(v: Dictionary) -> void: v["why"] = ["", "", "", "", ""],
		func(v: Dictionary) -> void: v["tricks"][0]["winner"] = (int(v["tricks"][0]["winner"]) + 1) % 4,
		func(v: Dictionary) -> void: v["tricks"][0]["winner"] = 4,
		func(v: Dictionary) -> void: v["tricks"][0]["leader"] = 4,
		func(v: Dictionary) -> void: v["tricks"][0]["leader"] = (int(v["tricks"][0]["leader"]) + 1) % 4,
		func(v: Dictionary) -> void: v["tricks"][0]["cards"].pop_back(),
		func(v: Dictionary) -> void: v["tricks"][0]["cards"][0] = v["tricks"][0]["cards"][1],
		func(v: Dictionary) -> void: v["tricks"][0]["cards"][0] = 52,
		func(v: Dictionary) -> void: v["tricks"][1]["cards"][0] = v["tricks"][0]["cards"][0],
		func(v: Dictionary) -> void: v["tricks"][0]["why"][0] = "magic",
		func(v: Dictionary) -> void: v["tricks"][0]["why"].pop_back(),
		func(v: Dictionary) -> void: v["tricks"][0]["why"] = "x",
		func(v: Dictionary) -> void: v["tricks"][0].erase("why"),
		func(v: Dictionary) -> void: v["tricks"][0] = 5,
		func(v: Dictionary) -> void: v["tricks"].append(v["tricks"][0]),
		func(v: Dictionary) -> void: v["tricks"] = "x",
		func(v: Dictionary) -> void: v.erase("tricks"),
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
	expect(scene.sheets.page == "" and not scene.sheets.is_open(), "the review does not open during the bidding or play")
	expect(scene.sheet_layer.get_child_count() == 0, "no sheet is drawn during play")

	var sample_log: Dictionary = {}
	for i in HANDS:
		scene.sheets.close_sheets()
		scene.next_seed = 1000 + i
		scene.new_game()
		_play_hand(scene)
		expect(scene.phase == "hand_end", "hand %d ends" % i)
		_check_log(scene, "hand %d" % i)
		if scene.phase == "hand_end":
			_check_pages(scene, "hand %d" % i)
			if i == 0:
				_check_nav(scene, "hand 0")
		if sample_log.is_empty():
			sample_log = scene.hand_log.duplicate(true)

	# The log survives a save as JSON.
	var log: Dictionary = scene.hand_log.duplicate(true)
	var clean: Dictionary = HandLog.valid(log)
	expect(not clean.is_empty(), "the finished hand's log is valid")
	var good: Dictionary = JSON.parse_string(JSON.stringify(log))
	expect(HandLog.valid(good) == clean, "the log is the same after a JSON round trip")
	expect(HandLog.valid(null).is_empty() and HandLog.valid({}).is_empty(), "no log, or an empty one, is refused")
	expect(not HandLog.valid(sample_log).is_empty(), "an earlier hand's log is valid too")

	var cases := _damaged_cases()
	var refused := 0
	for i in cases.size():
		var v: Dictionary = good.duplicate(true)
		cases[i].call(v)
		var untouched: Dictionary = v.duplicate(true)
		var result: Dictionary = HandLog.valid(v)
		if result.is_empty():
			refused += 1
		expect(result.is_empty(), "damaged log %d is refused" % i)
		expect(v == untouched, "damaged log %d is not changed by the check" % i)
	expect(refused >= 25, "at least 25 kinds of damaged log are refused (%d)" % refused)

	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("test_review checks=%d failures=%d (damaged logs refused: %d of %d)" % [checks, failures, refused, cases.size()])
	quit(1 if failures > 0 else 0)
