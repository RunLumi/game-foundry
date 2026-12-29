extends SceneTree
## Journeys through the real scene: a 1.0.2 save resumes; a hand resumes in the discard and in
## the pegging with identical state; a corrupt hand is refused; a finished match is recorded once
## and survives a reload; the QA win is not recorded; "New best hand: 29." is announced only when
## new; the hint lifts legal cards in both phases, its status begins "Hint: " and it has a reason;
## with the teaching switch on, every turn of a match shows a hint.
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
	var watchdog := create_timer(180.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: journey watchdog")
		quit(1))
	call_deferred("run")


func clear_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func write_save(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func new_scene():
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


## A finished match runs its win timers for about two seconds: let them end before the scene goes.
func retire(scene) -> void:
	if scene.phase == "finished" or scene.matches_played > 0:
		await create_timer(2.2).timeout
	scene.queue_free()
	await process_frame


func snapshot_of(s) -> Dictionary:
	return {
		"hands": s.hands.duplicate(true), "kept": s.kept.duplicate(true), "crib": s.crib.duplicate(true),
		"starter": s.starter, "stock": s.stock.duplicate(true), "seq": s.seq.duplicate(true),
		"total": s.total, "turn": s.turn, "last": s.last, "scores": s.scores.duplicate(true),
		"phase": s.phase, "dealer": s.dealer,
	}


func all_in(cards: Array, hand: Array) -> bool:
	for c in cards:
		if not c in hand:
			return false
	return true


func scenario_old_save() -> void:
	clear_save()
	write_save({"scores": [40, 35], "dealer": 1, "coach": 3, "best_hand": 12})
	var scene = new_scene()
	await process_frame
	expect(scene.scores == [40, 35], "old save: scores load")
	expect(scene.best_hand == 12, "old save: best_hand loads")
	expect(scene.phase == "discard", "old save: starts in discard")
	expect(scene.hands[0].size() == 6, "old save: six cards dealt")
	expect(scene.matches_played == 0, "old save: no record yet")
	await retire(scene)


func scenario_resume_peg() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_reset(7)
	scene.coach_step = 3
	scene.pick(scene.hands[0][0])
	scene.pick(scene.hands[0][1])
	scene.discard()
	if scene.turn == 0 and scene.phase == "peg":
		var legal: Array = R.legal(scene.hands[0], scene.total)
		if not legal.is_empty():
			scene.human_play(legal[0])
	expect(scene.phase == "peg", "resume peg: reached pegging before save")
	scene.persist()
	var before := snapshot_of(scene)
	scene.queue_free()
	await process_frame
	var again = new_scene()
	await process_frame
	var after := snapshot_of(again)
	for k in before.keys():
		expect(after[k] == before[k], "resume peg: %s differs before=%s after=%s" % [k, str(before[k]), str(after[k])])
	await retire(again)


func scenario_resume_discard() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_reset(5)
	scene.persist()
	var hand0: Array = scene.hands[0].duplicate()
	var hand1: Array = scene.hands[1].duplicate()
	scene.queue_free()
	await process_frame
	var again = new_scene()
	await process_frame
	expect(again.phase == "discard", "resume discard: still discarding")
	expect(again.hands[0] == hand0, "resume discard: human hand identical")
	expect(again.hands[1] == hand1, "resume discard: computer hand identical")
	await retire(again)


func scenario_corrupt_round() -> void:
	clear_save()
	var stock: Array = []
	for i in range(11, 51):
		stock.append(i)
	write_save({"scores": [0, 0], "dealer": 0, "coach": 3, "round": {
		"phase": "discard", "dealer": 0, "hands": [[0, 1, 2, 3, 4, 4], [5, 6, 7, 8, 9, 10]],
		"kept": [[], []], "crib": [], "starter": -1, "stock": stock, "seq": [], "total": 0,
		"turn": 1, "last": -1, "passed": [false, false]}})
	var scene = new_scene()
	await process_frame
	expect(scene.phase == "discard", "corrupt round: falls back to discard")
	expect(scene.hands[0].size() == 6 and scene.hands[1].size() == 6, "corrupt round: six cards each")
	var seen := {}
	for c in scene.hands[0] + scene.hands[1] + scene.stock:
		seen[c] = true
	expect(seen.size() == 52, "corrupt round: fresh deal holds all 52 distinct cards")
	await retire(scene)


func scenario_record_once() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_reset(21)
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	scene.scores = [119, 50]
	var rounds := 0
	while scene.phase != "finished" and rounds < 10:
		rounds += 1
		if scene.phase == "discard" and scene.hands[0].size() >= 2:
			scene.pick(scene.hands[0][0])
			scene.pick(scene.hands[0][1])
			scene.discard()
		if scene.phase == "peg":
			for _step in range(16):
				if scene.phase != "peg" or scene.turn != 0:
					break
				var legal: Array = R.legal(scene.hands[0], scene.total)
				if legal.is_empty():
					break
				scene.human_play(legal[0])
		if scene.phase == "counted":
			scene.deal()
	expect(scene.phase == "finished", "record: match finished within 10 rounds")
	expect(scene.matches_played == 1, "record: one finished match counted once")
	scene.persist()
	scene._record_match()
	expect(scene.matches_played == 1, "record: a second end does not count again")
	await retire(scene)
	var again = new_scene()
	await process_frame
	expect(again.matches_played == 1, "record: count survives reload")
	await retire(again)


func scenario_qa_win_not_recorded() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_mode("win")
	expect(scene.matches_played == 0, "qa win: does not write a record")
	scene.queue_free()
	await process_frame


func scenario_hint() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_reset(7)
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	scene.hint()
	expect(scene.selected.size() == 2 and all_in(scene.selected, scene.hands[0]), "hint discard: two of your cards lifted")
	expect(scene.why_text != "", "hint discard: a reason is given")
	expect(scene.status_text().contains("Hint: "), "hint discard: status holds 'Hint: ', got '%s'" % scene.status_text())
	scene.act()
	expect(scene.phase == "peg", "hint discard: the lifted pair is thrown")
	if scene.my_turn():
		scene.hint()
		var legal: Array = R.legal(scene.hands[0], scene.total)
		expect(scene.selected.size() == 1 and scene.selected[0] in legal, "hint peg: one legal card lifted")
		expect(scene.why_text != "", "hint peg: a reason is given")
		expect(scene.status_text().contains("Hint: "), "hint peg: status holds 'Hint: ', got '%s'" % scene.status_text())
	else:
		expect(false, "hint peg: it was not your turn after the throw")
	await retire(scene)


## The teaching switch: each of your turns shows "Hint: " before anything is touched.
func scenario_teach() -> void:
	clear_save()
	var scene = new_scene()
	await process_frame
	scene.qa_reset(31)
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	scene.teach = true
	var turns := 0
	var stuck := false
	var unhinted := 0
	for guard in 300:
		if scene.phase == "finished":
			break
		if scene.phase == "counted":
			scene.act()
		elif scene.my_turn():
			turns += 1
			if not scene.status_text().contains("Hint: "):
				unhinted += 1
			scene.hint()
			scene.act()
		else:
			stuck = true
			break
	expect(not stuck, "teach: the match never stalled on a computer turn")
	expect(turns >= 20, "teach: at least 20 of your turns played, got %d" % turns)
	expect(unhinted == 0, "teach: %d turns showed no hint" % unhinted)
	scene.teach = false
	scene.qa_reset(32)
	expect(not scene.status_text().contains("Hint: "), "teach: switch off, no hint on the next hand")
	await retire(scene)


func scenario_best_hand() -> void:
	for prior in [12, 29]:
		clear_save()
		var scene = new_scene()
		await process_frame
		scene.qa_reset(3)
		scene.phase = "peg"
		scene.hands = [[], []]
		scene.kept = [[4, 17, 30, 49], [0, 1, 2, 5]]
		scene.crib = [6, 7, 8, 9]
		scene.starter = 43
		scene.best_hand = prior
		scene.reduced_motion = true
		scene.motion.reduced_motion = true
		scene.instant = true
		scene.count_round()
		expect(scene.best_hand == 29, "best hand: best is 29 after count (prior %d)" % prior)
		expect(scene.new_best == (prior == 12), "best hand: new_best flag for prior %d" % prior)
		expect(scene.status_text().contains("New best hand: 29.") == (prior == 12),
			"best hand: status announces only a new best (prior %d)" % prior)
		scene.queue_free()
		await process_frame


func run() -> void:
	await scenario_old_save()
	await scenario_resume_peg()
	await scenario_resume_discard()
	await scenario_corrupt_round()
	await scenario_record_once()
	await scenario_qa_win_not_recorded()
	await scenario_hint()
	await scenario_teach()
	await scenario_best_hand()
	clear_save()
	print("test_journey checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
