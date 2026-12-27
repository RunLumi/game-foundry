extends SceneTree
## Whatever changes the table keeps its promises: a stuck table always offers the way back, the
## sentence behind "?" is about the cards that are there, and reopening the app asks for nothing.
const R = preload("res://scripts/rules.gd")
const HintSearch = preload("res://scripts/hint_search.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
var checks := 0
var failures := 0
var asked := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("FAIL: state watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("freecell_v1") or f.begins_with("foundry_review"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _play(scene: Node, m: Dictionary) -> void:
	scene.hint_move = {}
	scene.sel = {"from": m["from"], "i": m["i"], "n": m["n"]}
	scene._try(m, -1)


## Plays without a plan until a numbered deal is stuck.
func _get_stuck(scene: Node) -> void:
	for n in range(1, 90):
		scene.new_deal(n)
		for k in 70:
			var m := HintSearch.greedy(scene)
			if m.is_empty() or scene.done or scene.stuck():
				break
			_play(scene, m)
		if scene.stuck():
			return


func _open_help(scene: Node) -> String:
	scene.sheets.open_help()
	var why: Node = scene.sheet_layer.find_child("WhyLabel", true, false)
	var text := "" if why == null else str(why.get("text"))
	scene.sheets.close_sheets()
	return text


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await process_frame
	await process_frame

	_get_stuck(scene)
	expect(scene.stuck() and scene.can_go_back(), "deal %d is stuck and offers the way back" % scene.deal_no)
	for on in [false, true]:
		scene.set_auto_home(on)
		expect(not scene.stuck() or scene.can_go_back(), "still so after the switch for safe cards is %s" % on)
	var deal: int = scene.deal_no
	scene.play_daily()
	expect(scene.daily_day >= 0, "the daily deal is open")
	scene.next_deal()
	expect(scene.deal_no == deal and scene.stuck() and scene.can_go_back(), "back from the daily deal, the stuck deal still offers it")

	# Reopened three days running on the stuck table, with the review system ready to ask.
	scene.queue_free()
	await process_frame
	scene = _spawn()
	scene.review = ReviewBridge.new("user://foundry_review_test.json", func(_a = null, _b = null) -> bool:
		asked += 1
		return true)
	scene.review.load_state()
	var before: int = scene.review.completions()
	scene.instant = false
	scene.home_game = {}
	expect(scene._restore(scene.read_data()["game"]) and scene.stuck(), "the stuck table is back")
	scene._look_back()
	expect(scene.review.completions() == before, "a table that was stuck before it was closed is not a new round")
	scene.instant = true
	await create_timer(1.8).timeout
	expect(asked == 0, "and nothing asks for a review")

	# The sentence behind "?" goes with the cards it is about.
	scene.new_deal(9)
	scene.hint()
	expect(scene.why_text != "" and _open_help(scene) == scene.why_text, "a hint is explained")
	_play(scene, scene.hint_line[0])
	expect(scene.why_text == "" and _open_help(scene) == "", "once it is played, nothing old is shown")
	scene.hint()
	scene.undo()
	expect(scene.why_text == "", "nor after Undo")
	scene.hint()
	scene.restart_deal()
	expect(scene.why_text == "", "nor after Start over")
	scene.qa_mode("lost")
	expect(scene.why_text.contains("Go back takes you"), "a lost position is explained")
	scene.instant = true
	scene.go_back()
	expect(not scene.why_text.contains("Go back takes you"), "and not any more after Go back")

	# A change of language: the refused run is explained in the new one.
	scene.qa_mode("room")
	var english: String = scene.why_text
	scene.set_language("de")
	scene.relocalize()
	expect(scene.why_text != "" and scene.why_text != english and scene.why_text.contains("Platz"), "the room for a run is explained in German (%s)" % scene.why_text)
	scene.set_language("en")
	scene.relocalize()
	expect(scene.why_text == english, "and in English again")

	# A card in a free cell, tapped onto another empty cell, is put down without a false reason.
	scene.instant = true
	scene.new_deal(9)
	_play(scene, {"from": "col", "i": 0, "to": "cell", "j": 0, "n": 1})
	var c: int = scene.st["cells"][0]
	if c != -1:
		scene.face(c).pressed.emit()
		expect(not scene.sel.is_empty(), "the card is picked up")
		scene.board.cell_slots[2].pressed.emit()
		expect(scene.sel.is_empty() and scene.note == "" and scene.st["cells"][0] == c, "and put down again")

	# The same cards in other places: the kept line is not used, and the hint is a legal, sure move.
	for n in range(1, 30):
		scene.new_deal(n)
		for k in 12:
			scene.hint()
			var m: Dictionary = scene.hint_move.duplicate()
			expect(scene.hint_sure and R.can_move(scene.st, m), "deal %d: the hint is sure" % n)
			if m["to"] == "cell" and (scene.st["cells"] as Array).count(-1) > 1:
				m["j"] = (scene.st["cells"] as Array).rfind(-1)
				_play(scene, m)
				var solves: int = scene.hint_solves
				# (The parked card can go home at once; then the table is the one the line expects.)
				var same: bool = HintSearch.place(scene.st) == scene.hint_line_key
				scene.hint()
				expect(scene.hint_solves == solves + (0 if same else 1) and scene.hint_sure, "deal %d: another cell than the lit one makes the hint think again" % n)
				break
			_play(scene, m)

	# With the switch off, a deal that a search without safe moves gives up on is still a sure win.
	scene.set_auto_home(false)
	scene.new_deal(914)
	scene.hint()
	expect(scene.hint_sure and not scene.why_text.contains("Undo may help"), "deal 914 has a sure hint with the switch off")
	scene.queue_free()
	await process_frame
	_clean()
	print("test_state_changes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
