extends SceneTree
## Saves written by 1.0.2 (no "before", "lang" or "last_hand"; every number comes back as a float
## after JSON) load through the real scene. A good discard, a good pegging, an empty round, and a
## match at 121 restore exactly. Damaged rounds and damaged scores never crash: they give a fresh
## 12-card deal, with the scores kept when they are valid.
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
	var watchdog := create_timer(150.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: old save watchdog")
		quit(1))
	call_deferred("run")


func write_state(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


## Starts the game on a 1.0.2 save and waits one frame for it to load.
func load_state(state: Dictionary) -> Node:
	write_state(state)
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene


## The 1.0.2 state keys (no before, lang or last_hand), with the given round and scores.
func state_with(round: Variant, scores: Variant = [40, 35]) -> Dictionary:
	return {"scores": scores, "dealer": 1, "coach": 3, "reduced_motion": false, "four_colour": false,
		"teach": false, "best_hand": 12, "round": round, "matches_played": 2, "matches_won": 1}


## A 52-card order from a fixed seed (Fisher-Yates, as the game shuffles).
func deck_from_seed(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var d := R.deck()
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	return d


func discard_round() -> Dictionary:
	var d := deck_from_seed(77)
	return {"phase": "discard", "dealer": 1, "hands": [d.slice(0, 6), d.slice(6, 12)], "kept": [[], []],
		"crib": [], "starter": -1, "stock": d.slice(12, 52), "seq": [], "total": 0, "turn": 0, "last": -1,
		"passed": [false, false]}


## Pegging with nothing played yet: four kept cards each, the crib and the starter drawn.
func peg_round() -> Dictionary:
	var d := deck_from_seed(77)
	var k0: Array = d.slice(0, 4)
	var k1: Array = d.slice(6, 10)
	return {"phase": "peg", "dealer": 1, "hands": [k0.duplicate(), k1.duplicate()], "kept": [k0, k1],
		"crib": [d[4], d[5], d[10], d[11]], "starter": d[12], "stock": d.slice(13, 52), "seq": [], "total": 0,
		"turn": 0, "last": -1, "passed": [false, false]}


## One damage of each kind to a round. Each one must be refused, never crash.
func damaged(base: Dictionary, kind: String) -> Dictionary:
	var r: Dictionary = base.duplicate(true)
	match kind:
		"missing_key":
			r.erase("stock")
		"wrong_type":
			r["hands"] = "six cards"
		"repeated_card":
			r["stock"][0] = r["hands"][0][0]
		"negative":
			r["starter"] = -5
		"one_billion":
			r["total"] = 1e9
		"text_for_number":
			r["turn"] = "zero"
		"nested_null":
			r["hands"][1][0] = null
	return r


func fresh_deal_ok(scene, scores: Array, label: String) -> void:
	expect(scene.phase == "discard", "%s: a fresh hand in discard, got %s" % [label, scene.phase])
	expect(scene.hands[0].size() == 6 and scene.hands[1].size() == 6, "%s: six cards each" % label)
	var seen := {}
	for c in scene.hands[0] + scene.hands[1] + scene.stock:
		seen[c] = true
	expect(seen.size() == 52, "%s: the fresh deal holds 52 distinct cards" % label)
	expect(scene.scores == scores, "%s: scores %s, expected %s" % [label, str(scene.scores), str(scores)])


func scenario_good_saves() -> void:
	var dr := discard_round()
	var scene = await load_state(state_with(dr))
	expect(scene.phase == "discard" and scene.dealer == 1, "good discard: resumes in discard, dealer 1")
	expect(scene.hands[0] == dr["hands"][0] and scene.hands[1] == dr["hands"][1], "good discard: hands identical")
	expect(scene.stock == dr["stock"], "good discard: stock identical")
	expect(scene.scores == [40, 35] and scene.best_hand == 12, "good discard: scores and best hand load")
	expect(scene.before == [40, 35], "good discard: no 'before' key means the back pegs stand at the score")
	expect(scene.last_hand.is_empty(), "good discard: no last hand in a 1.0.2 save")
	scene.queue_free()
	await process_frame

	var pr := peg_round()
	scene = await load_state(state_with(pr))
	expect(scene.phase == "peg" and scene.turn == 0, "good peg: resumes in pegging on your turn")
	expect(scene.kept == pr["kept"], "good peg: kept cards identical")
	expect(scene.crib == pr["crib"] and scene.starter == pr["starter"], "good peg: crib and starter identical")
	expect(scene.stock == pr["stock"], "good peg: stock identical")
	scene.queue_free()
	await process_frame

	scene = await load_state(state_with({}))
	fresh_deal_ok(scene, [40, 35], "empty round")
	scene.queue_free()
	await process_frame

	scene = await load_state(state_with(dr, [121, 97]))
	expect(scene.phase == "finished" and scene.winner() == 0, "goal: 121 ends the match, got phase %s" % scene.phase)
	expect(scene.scores == [121, 97], "goal: scores 121 and 97 kept")
	await retire(scene)


func scenario_damaged_rounds() -> void:
	for base_name in ["discard", "peg"]:
		var base: Dictionary = discard_round() if base_name == "discard" else peg_round()
		for kind in ["missing_key", "wrong_type", "repeated_card", "negative", "one_billion", "text_for_number", "nested_null"]:
			var scene = await load_state(state_with(damaged(base, kind)))
			fresh_deal_ok(scene, [40, 35], "damaged %s round, %s" % [base_name, kind])
			scene.queue_free()
			await process_frame


func scenario_damaged_scores() -> void:
	var dr := discard_round()
	var cases := {
		"one_billion": [[1e9, 5], [0, 0]],
		"text": [["a", 3], [0, 0]],
		"negative": [[-4, 3], [0, 0]],
		"null": [[null, 3], [0, 0]],
		"nested": [[[1], 3], [0, 0]],
		"short": [[40], [0, 0]],
	}
	for name in cases:
		var scene = await load_state(state_with(dr, cases[name][0]))
		fresh_deal_ok(scene, cases[name][1], "damaged scores, %s" % name)
		scene.queue_free()
		await process_frame
	var missing := state_with(dr)
	missing.erase("scores")
	var scene = await load_state(missing)
	fresh_deal_ok(scene, [0, 0], "scores key missing")
	scene.queue_free()
	await process_frame
	# Valid scores with a damaged dealer: the scores are valid, so they must be kept.
	var bad_dealer := state_with(dr)
	bad_dealer["dealer"] = 5
	scene = await load_state(bad_dealer)
	fresh_deal_ok(scene, [40, 35], "valid scores, damaged dealer")
	scene.queue_free()
	await process_frame


func retire(scene) -> void:
	await create_timer(2.2).timeout
	scene.queue_free()
	await process_frame


func run() -> void:
	await scenario_good_saves()
	await scenario_damaged_rounds()
	await scenario_damaged_scores()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("test_old_save checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
