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
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.phase == "pass":
			scene.hint()
			scene.confirm_pass()
		elif scene.phase == "play" and scene.turn == 0:
			scene.play_human(scene.hint_card if scene.hint_card >= 0 else R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
			scene.hint_card = -1
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 300, "a hand finishes")


## The cards a seat held in play: its dealt hand less what it passed, plus what it was passed.
func _held(log: Dictionary, s: int) -> Array:
	var out: Array = []
	var passed: Array = log["passed"]
	for c in log["hands"][s]:
		if passed.is_empty() or not c in passed[s]:
			out.append(c)
	if not passed.is_empty():
		for from in 4:
			if R.pass_target(from, log["dir"]) == s:
				out.append_array(passed[from])
	return out


## The hand log of a finished hand: who played what, and why.
func _check_log(scene: Node, tag: String) -> void:
	var log: Dictionary = scene.hand_log
	expect(not log.is_empty(), "%s: the finished hand has a log" % tag)
	if log.is_empty():
		return
	var tricks: Array = log["tricks"]
	expect(tricks.size() == 13, "%s: thirteen tricks in the log (%d)" % [tag, tricks.size()])
	var taken := [0, 0, 0, 0]
	var played := [[], [], [], []]
	for t in tricks:
		var w: int = t["winner"]
		expect(w == R.seat_of(t["leader"], R.winning_index(t["cards"])), "%s: the winner of a trick takes it" % tag)
		for c in t["cards"]:
			taken[w] += R.points_of(c)
		for i in 4:
			var seat := R.seat_of(t["leader"], i)
			played[seat].append(t["cards"][i])
			var code: String = t["why"][i]
			if seat == 0:
				expect(code == "", "%s: your own card has no reason" % tag)
			else:
				expect(code != "" and HandLog.WHY.has(code), "%s: seat %d has a known reason (%s)" % [tag, seat, code])
	for s in 4:
		expect(taken[s] == int(scene.result["taken"][s]), "%s: seat %d's points in the log equal the hand's (%d, %d)" % [tag, s, taken[s], scene.result["taken"][s]])
		var want := _held(log, s)
		var got: Array = played[s].duplicate()
		want.sort()
		got.sort()
		expect(got == want, "%s: seat %d played the cards it held after passes" % [tag, s])


func _card_count(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Button", true, false):
		if c is CardFace:
			n += 1
	return n


func _back_button(scene: Node) -> Button:
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		if b is Button and (b as Button).is_visible_in_tree() and (b as Button).text == "Back":
			return b
	return null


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
		var want_cards := 52 if at == 0 else int(scene.hand_log["tricks"][at - 1]["cards"].size())
		expect(shown == want_cards, "%s: page %d shows %d cards (%d)" % [tag, at, want_cards, shown])
	scene.sheets.open_review(4)
	var back := _back_button(scene)
	expect(back != null, "%s: the review has a Back button" % tag)
	if back != null:
		back.pressed.emit()
	expect(scene.sheets.page == "hand", "%s: Back from the review returns to the hand sheet" % tag)
	scene.sheets.close_sheets()


func _damaged_cases() -> Array:
	return [
		func(v: Dictionary) -> void: v.erase("hands"),
		func(v: Dictionary) -> void: v["hands"].pop_back(),
		func(v: Dictionary) -> void: v["hands"][1][0] = v["hands"][0][0],
		func(v: Dictionary) -> void: v["hands"][0][0] = 60,
		func(v: Dictionary) -> void: v["dir"] = 4,
		func(v: Dictionary) -> void: v["tricks"][0]["winner"] = (int(v["tricks"][0]["winner"]) + 1) % 4,
		func(v: Dictionary) -> void: v["tricks"][0]["why"][0] = "magic",
		func(v: Dictionary) -> void: v["tricks"][0]["why"].pop_back(),
		func(v: Dictionary) -> void: v["tricks"].append(v["tricks"][0]),
		func(v: Dictionary) -> void: v["tricks"][0]["leader"] = 4,
		func(v: Dictionary) -> void: v["passed"][0].pop_back(),
		func(v: Dictionary) -> void: v["passed"][0][0] = v["hands"][1][0],
		func(v: Dictionary) -> void: v["tricks"][0]["cards"].pop_back(),
		func(v: Dictionary) -> void: v["hands"] = "abc",
		func(v: Dictionary) -> void: v["tricks"][0]["cards"][0] = v["tricks"][1]["cards"][0],
		func(v: Dictionary) -> void: v.erase("why"),
		func(v: Dictionary) -> void: v["tricks"][0] = 5,
		func(v: Dictionary) -> void: v["passed"] = "x",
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

	var first_pages := false
	var sample_log: Dictionary = {}
	for i in HANDS:
		scene.sheets.close_sheets()
		scene.next_seed = 1000 + i
		scene.new_game()
		_play_hand(scene)
		expect(scene.phase == "hand_end", "hand %d ends" % i)
		_check_log(scene, "hand %d" % i)
		if not first_pages and scene.phase == "hand_end":
			_check_pages(scene, "hand %d" % i)
			first_pages = true
		elif scene.phase == "hand_end":
			scene.sheets.open_review(0)
			expect(scene.sheets.page == "review", "hand %d: page 0 opens" % i)
			scene.sheets.open_review(4)
			expect(_card_count(scene.sheet_layer) == 4, "hand %d: trick page 4 shows four cards" % i)
			scene.sheets.close_sheets()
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
	var refused := 0
	for i in cases.size():
		var v: Dictionary = good.duplicate(true)
		cases[i].call(v)
		if HandLog.valid(v).is_empty():
			refused += 1
		expect(HandLog.valid(v).is_empty(), "damaged log %d is refused" % i)
	expect(refused >= 12, "at least 12 kinds of damaged log are refused (%d)" % refused)
	expect(HandLog.valid(sample_log).size() > 0, "an earlier hand's log is valid too")

	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
