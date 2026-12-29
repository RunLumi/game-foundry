extends SceneTree
## The last-hand record over 60 seeded hands with random throws and pegging: it holds the cards
## really thrown and kept; the report ranks fifteen throws with the right place; ten hands match a
## brute-force average over the 46 possible starters; the button stays off while a hand is being
## counted and the sheet never shows that hand; 30+ damaged records are refused; the record
## survives a save and reload; a match that ends after the first hand lists only that hand.
const R = preload("res://scripts/rules.gd")
const LastHand = preload("res://scripts/last_hand.gd")
const Hud = preload("res://scripts/hud.gd")
const MAIN := "res://scenes/main.tscn"
const SAVE := "user://playtest_v1.json"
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
		push_error("FAIL: last hand watchdog")
		quit(1))
	call_deferred("run")


func clear_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


func fresh_scene() -> Node:
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await process_frame
	return scene


## Throws two random cards of the six; returns [thrown, the four kept].
func throw_random(scene, rng: RandomNumberGenerator) -> Array:
	var six: Array = scene.hands[0].duplicate()
	var i1 := rng.randi_range(0, 5)
	var i2 := (i1 + rng.randi_range(1, 5)) % 6
	var thrown: Array = [six[i1], six[i2]]
	var kept: Array = six.filter(func(c: int) -> bool: return not c in thrown)
	scene.pick(thrown[0])
	scene.pick(thrown[1])
	scene.discard()
	return [thrown, kept]


## Plays your cards at random legal choices until the hand is over (the count then starts).
func play_out(scene, rng: RandomNumberGenerator) -> void:
	var guard := 0
	while scene.phase == "peg" and guard < 40:
		guard += 1
		if scene.turn != 0:
			break
		var legal: Array = R.legal(scene.hands[0], scene.total)
		if legal.is_empty():
			break
		scene.human_play(legal[rng.randi_range(0, legal.size() - 1)])


## Average count of your four cards over the 46 starters not among the six: no shortcut.
func brute_hand(thrown: Array, six: Array) -> float:
	var keep: Array = six.filter(func(c: int) -> bool: return not c in thrown)
	var sum := 0.0
	var starters := 0
	for s in 52:
		if s in six:
			continue
		starters += 1
		sum += float(R.hand_points(keep, s)["total"])
	return sum / float(starters)


func labels_in(node: Node, out: Array) -> Array:
	if node is Label:
		out.append(node.text)
	for c in node.get_children():
		labels_in(c, out)
	return out


## The hand titles a record should show on the sheet, in count order.
func expected_titles(rec: Dictionary) -> Array:
	var d: int = rec["dealer"]
	var stages := [[rec["kept"][1 - d], 1 - d, false], [rec["kept"][d], d, false], [rec["crib"], d, true]]
	var out: Array = []
	for s in int(rec["counts"]):
		var st: Array = stages[s]
		var name := Hud.whose_crib(st[1]) if st[2] else Hud.whose_hand(st[1])
		out.append("%s: %d" % [name, int(R.hand_points(st[0], rec["starter"], st[2])["total"])])
	return out


## Records with one thing wrong each. Every one must be refused.
func mutants(rec: Dictionary) -> Array:
	var out: Array = []
	var edits: Array = [
		func(c: Dictionary) -> void: c.erase("kept"),
		func(c: Dictionary) -> void: c.erase("crib"),
		func(c: Dictionary) -> void: c.erase("starter"),
		func(c: Dictionary) -> void: c.erase("dealer"),
		func(c: Dictionary) -> void: c.erase("counts"),
		func(c: Dictionary) -> void: c["kept"] = "cards",
		func(c: Dictionary) -> void: c["kept"] = [c["kept"][0]],
		func(c: Dictionary) -> void: c["kept"] = [],
		func(c: Dictionary) -> void: c["kept"][0].pop_back(),
		func(c: Dictionary) -> void: c["kept"][1].append(0),
		func(c: Dictionary) -> void: c["kept"][0] = [],
		func(c: Dictionary) -> void: c["kept"][0][0] = 52,
		func(c: Dictionary) -> void: c["kept"][0][0] = -1,
		func(c: Dictionary) -> void: c["kept"][0][0] = 1.5,
		func(c: Dictionary) -> void: c["kept"][0][0] = null,
		func(c: Dictionary) -> void: c["kept"][1][1] = c["kept"][0][0],
		func(c: Dictionary) -> void: c["crib"] = c["crib"].slice(0, 3),
		func(c: Dictionary) -> void: c["crib"].append(7),
		func(c: Dictionary) -> void: c["crib"][3] = 60,
		func(c: Dictionary) -> void: c["crib"][0] = c["starter"],
		func(c: Dictionary) -> void: c["crib"] = "cards",
		func(c: Dictionary) -> void: c["starter"] = 52,
		func(c: Dictionary) -> void: c["starter"] = -1,
		func(c: Dictionary) -> void: c["starter"] = "7",
		func(c: Dictionary) -> void: c["starter"] = 1.5,
		func(c: Dictionary) -> void: c["starter"] = c["kept"][0][0],
		func(c: Dictionary) -> void: c["dealer"] = 2,
		func(c: Dictionary) -> void: c["dealer"] = -1,
		func(c: Dictionary) -> void: c["dealer"] = "0",
		func(c: Dictionary) -> void: c["dealer"] = 1e9,
		func(c: Dictionary) -> void: c["counts"] = 0,
		func(c: Dictionary) -> void: c["counts"] = 4,
		func(c: Dictionary) -> void: c["counts"] = 1.5,
		func(c: Dictionary) -> void: c["counts"] = "3",
	]
	for edit in edits:
		var c: Dictionary = rec.duplicate(true)
		edit.call(c)
		out.append(c)
	for junk in [[1, 2], null, 42]:
		out.append(junk)
	return out


func run() -> void:
	clear_save()
	var scene = await fresh_scene()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 2029
	var record: Dictionary = {}
	for h in 60:
		scene.scores = [0, 0]
		scene.dealer = h % 2
		scene.match_recorded = false
		scene.next_seed = 5000 + h
		scene.deal()
		var t: Array = throw_random(scene, rng)
		var thrown: Array = t[0]
		var mine: Array = t[1]
		expect(sorted(scene.kept[0]) == sorted(mine), "hand %d: kept four are the cards not thrown" % h)
		play_out(scene, rng)
		expect(scene.phase == "counted", "hand %d: pegging ended in counted, got %s" % [h, scene.phase])
		record = scene.last_hand.duplicate(true)
		expect(sorted(record["kept"][0]) == sorted(mine), "hand %d: record holds the kept four" % h)
		expect(sorted(record["crib"].slice(0, 2)) == sorted(thrown), "hand %d: record holds the cards thrown" % h)
		expect(record["starter"] == scene.starter and record["dealer"] == h % 2 and record["counts"] == 3,
			"hand %d: record starter, dealer and counts" % h)
		var report: Dictionary = LastHand.throw_report(record)
		expect(report["options"].size() == 15, "hand %d: fifteen throws in the report" % h)
		var at: int = report["at"]
		expect(sorted(report["options"][at]["throw"]) == sorted(thrown), "hand %d: your throw is at index at" % h)
		var place := 1
		for o in report["options"]:
			if o["net"] > report["options"][at]["net"] + 0.05:
				place += 1
		expect(report["place"] == place, "hand %d: place %d, expected %d" % [h, report["place"], place])
		if h % 6 == 0:
			var six: Array = sorted(mine + thrown)
			for o in report["options"]:
				expect(absf(brute_hand(o["throw"], six) - float(o["hand"])) < 1e-6,
					"hand %d: hand average %s differs from brute force" % [h, str(o["throw"])])
				var want: float = o["hand"] + o["crib"] if h % 2 == 0 else o["hand"] - o["crib"]
				expect(absf(want - float(o["net"])) < 1e-6, "hand %d: net is hand plus or minus crib" % h)

	# The button and the sheet while the hand is being counted (the count runs step by step here).
	scene.reduced_motion = false
	scene.motion.reduced_motion = false
	scene.instant = false
	scene.scores = [0, 0]
	scene.dealer = 0
	scene.next_seed = 7001
	scene.deal()
	throw_random(scene, rng)
	play_out(scene, rng)
	expect(scene.phase == "counted" and scene.count_index == 0, "count: the hand waits at its first step")
	expect(scene.hud.last_btn.disabled, "count: last hand button is off while the hand is counted")
	scene.sheets.open_last_hand()
	expect(scene.sheets.page != "last", "count: the sheet does not show the hand being counted")
	scene.sheets.close_sheets()
	while scene.count_index < scene.count_steps.size():
		scene._reveal_next()
	expect(not scene.hud.last_btn.disabled, "count: last hand button is on once the count is over")
	scene.sheets.open_last_hand()
	expect(scene.sheets.page == "last", "count: the sheet opens after the count")
	var shown := labels_in(scene.sheet_layer, [])
	for title in expected_titles(scene.last_hand):
		expect(title in shown, "sheet: shows '%s'" % title)
	scene.sheets.close_sheets()
	record = scene.last_hand.duplicate(true)
	expect(LastHand.valid(record) == record, "record: a good record is accepted unchanged")

	var refused := 0
	var bad := mutants(record)
	for m in bad:
		if LastHand.valid(m).is_empty():
			refused += 1
		else:
			expect(false, "damaged record accepted: %s" % str(m))
	expect(bad.size() >= 30, "damaged: at least 30 damaged records, got %d" % bad.size())
	expect(refused == bad.size(), "damaged: all %d refused, got %d" % [bad.size(), refused])

	scene.persist()
	scene.queue_free()
	await process_frame
	scene = await fresh_scene()
	expect(scene.last_hand == record, "reload: the record survives a save and reload")
	scene.queue_free()
	await process_frame

	# A match that ends after the first counted hand: only that hand is listed.
	scene = await fresh_scene()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	scene.qa_reset(9)
	scene.phase = "peg"
	scene.hands = [[], []]
	scene.kept = [[0, 1, 2, 5], [4, 17, 30, 49]]
	scene.crib = [6, 7, 8, 9]
	scene.starter = 43
	scene.dealer = 0
	scene.scores = [0, 118]
	scene.count_round()
	expect(scene.winner() == 1, "one hand: the match is over after the first count")
	expect(scene.last_hand["counts"] == 1, "one hand: the record counts one hand")
	scene.sheets.open_last_hand()
	var titles := labels_in(scene.sheet_layer, [])
	var hand_titles := 0
	for t in titles:
		if t.begins_with(Hud.whose_hand(0) + ": ") or t.begins_with(Hud.whose_hand(1) + ": ") \
				or t.begins_with(Hud.whose_crib(0) + ": ") or t.begins_with(Hud.whose_crib(1) + ": "):
			hand_titles += 1
	expect(hand_titles == 1, "one hand: the sheet lists one hand, got %d" % hand_titles)
	expect(("%s: 29" % Hud.whose_hand(1)) in titles, "one hand: the counted hand is the computer's 29")
	scene.sheets.close_sheets()
	await create_timer(2.2).timeout
	scene.queue_free()
	await process_frame

	clear_save()
	print("test_last_hand checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
