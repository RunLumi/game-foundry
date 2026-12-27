extends SceneTree
## A save written by 1.0.1 (no "practice", no "log" in the hand; one variant also without
## "moon_noted") resumes the same hand, plays it to its end without errors, offers no review for
## that hand, and the next hand has one.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SAVE := "user://hearts_v1.json"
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


## The hand as 1.0.1 wrote it at the start of play: the deal of seed 77 with the passes made,
## the leader to play, nothing taken yet.
func _hand_1_0_1(with_moon_noted: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var d := R.deck()
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	var passes: Array = []
	for s in 4:
		passes.append(AI.choose_pass(hands[s]))
	for s in 4:
		for c in passes[s]:
			hands[s].erase(c)
	for s in 4:
		hands[R.pass_target(s, R.LEFT)].append_array(passes[s])
	var leader := R.first_leader(hands)
	var hand := {"hands": hands, "won": [[], [], [], []], "trick": [], "leader": leader, "turn": leader,
		"broken": false, "seen": [], "voids": [[], [], [], []], "phase": "play", "pass_dir": R.LEFT,
		"received": passes[3].duplicate()}
	if with_moon_noted:
		hand["moon_noted"] = -1
	return hand


func _write(hand: Dictionary) -> void:
	var state := {"scores": [0, 0, 0, 0], "hand_no": 1, "target": 100, "next_target": 0, "coach": 3,
		"reduced_motion": false, "four_colour": false, "games_played": 0, "games_won": 0, "moons": 0,
		"clean_hands": 0, "game_recorded": false, "hand": hand}
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)  # computer turns wait on the timer until the test has looked at the hand
	return scene


func _resume_and_finish(variant: String, moon_key: bool) -> void:
	var saved := _hand_1_0_1(moon_key)
	_write(saved)
	var scene := _scene()
	await process_frame
	expect(scene.phase == "play", "%s: the 1.0.1 hand resumes in play" % variant)
	expect(scene.hands == saved["hands"], "%s: the same four hands come back" % variant)
	expect(scene.trick == saved["trick"] and scene.leader == saved["leader"], "%s: the same trick and leader" % variant)
	expect(scene.practice == false, "%s: the hand is not practice" % variant)
	expect(scene.hand_log.is_empty(), "%s: no log is invented for the old hand" % variant)
	expect(scene.moon_noted == -1, "%s: no moon note yet" % variant)
	scene.step_timer.stop()
	scene.instant = true
	scene._pump()
	# Play the hand out: your turns take the first legal card, computer turns run at once.
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		if scene.phase == "play" and scene.turn == 0:
			scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(guard < 300, "%s: the old hand plays to its end" % variant)
	expect(scene.phase == "hand_end", "%s: the old hand ends" % variant)
	expect(scene.hand_log.is_empty(), "%s: the finished old hand offers no review" % variant)
	scene.sheets.close_sheets()
	scene.sheets.open_review(0)
	expect(scene.sheets.page == "", "%s: no review opens for the old hand" % variant)
	# The next hand is a real one and has a review.
	scene.next_hand()
	expect(scene.phase == "pass" or scene.phase == "play", "%s: the next hand is dealt" % variant)
	expect(scene.hand_no == 2, "%s: the next hand is hand 2" % variant)
	var guard2 := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard2 < 300:
		guard2 += 1
		if scene.phase == "pass":
			scene.hint()
			scene.confirm_pass()
		elif scene.phase == "play" and scene.turn == 0:
			scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
		elif scene.phase == "trick":
			scene.collect()
		else:
			scene._pump()
	expect(not scene.hand_log.is_empty() and scene.hand_log["tricks"].size() == 13, "%s: the next hand has its log" % variant)
	scene.sheets.close_sheets()
	scene.sheets.open_review(0)
	expect(scene.sheets.page == "review", "%s: the next hand offers its review" % variant)
	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	await _resume_and_finish("1.0.1 with moon_noted", true)
	await _resume_and_finish("1.0.1 without moon_noted", false)
	_clean()
	print("test_old_save: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
