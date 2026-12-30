extends SceneTree
## Nothing is shown too fast, too early or not at all: with Reduce motion every line of the count
## waits for the key; a second tap on the key does not hit what it has just become; the computer's
## card stays in sight after a Go; news is not hidden by the hint at every turn; a sheet pauses the
## count and never swallows the result of the match; the menu does not give a running count away;
## screen readers hear the card's name in the player's language and never a hidden card.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: pace watchdog")
		quit(1))
	_run.call_deferred()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	root.size = Vector2i(375, 667)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(6)
	s.reduced_motion = true
	s.motion.reduced_motion = true
	await _count_by_hand(s)
	await _key_rests(s)
	_go_stays_in_sight(s)
	_hint_and_news(s)
	await _sheet_pauses(s)
	_names(s)
	s.queue_free()
	await _settle()
	print("test_pace checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _count_by_hand(s: Node) -> void:
	s.qa_reset(40, 1)
	s.coach_step = 2  # a new player's first count
	s.QA.auto(s)
	expect(s.phase == "counted" and s.count_index == 0, "Reduce motion: the count starts with nothing revealed")
	await create_timer(s.COUNT_STEP_S + 0.3).timeout
	expect(s.count_index == 0, "Reduce motion: no line appears by itself")
	var stages := {}
	while s.count_index < s.count_steps.size():
		s.act()
		stages[s.count_step()["stage"]] = true
		if s.count_index < s.count_steps.size():
			expect(s.hud.key_btn.text == "Next count", "the key offers the next line")
	expect(stages.size() == 3, "all three hands were shown, got %d" % stages.size())
	expect(s.coach_step == s.COACH_STEPS, "the coach is done after the first count")
	expect(s.status_text().contains("next."), "the line says who deals next: %s" % s.status_text())


## Waits by the clock the key uses. A scene timer runs on frame time, which one slow frame can put
## ahead of it, and then the tap comes too early.
func _until_key_rested(s: Node) -> void:
	while Time.get_ticks_msec() - s.hud.key_since < s.hud.KEY_REST_MS:
		await process_frame


func _key_rests(s: Node) -> void:
	s.qa_reset(40, 1)
	s.QA.auto(s)
	while s.count_index < s.count_steps.size() - 1:
		s.act()
	await _until_key_rested(s)
	s.hud.key_btn.pressed.emit()
	expect(s.count_index == s.count_steps.size() and s.hud.key_btn.text == "Next deal", "the last line shows and the key changes")
	s.hud.key_btn.pressed.emit()
	expect(s.phase == "counted", "a second tap at once does not deal")
	await _until_key_rested(s)
	s.hud.key_btn.pressed.emit()
	expect(s.phase == "discard", "a tap after that deals")


## You hold a king that does not fit; the computer plays its two and takes the Go.
func _go_stays_in_sight(s: Node) -> void:
	s.qa_reset(7)
	var two := 1
	_peg(s, [[12, 25], [two, 4]], [11, 24, 6], 27)  # two makes 29, the five would pass 31
	s.turn = 1
	s.news = []
	s.advance()
	s.render()
	expect(s.total != 29 or s.seq.is_empty() or two in s.seq, "the count went on")
	expect(two in s.done or two in s.seq, "the computer's card is kept in sight")
	expect(s.face(two).visible, "its face is on the table")
	expect(s.status_text().contains(R.name_card(two)), "the line names it: %s" % s.status_text())


func _peg(s: Node, hands: Array, seq: Array, total: int) -> void:
	s.phase = "peg"
	s.hands = hands
	s.kept = [hands[0] + [seq[0], seq[2]], hands[1] + [seq[1], 50]]
	s.crib = [30, 31, 32, 33]
	s.starter = 40
	s.seq = seq
	s.done = []
	s.total = total
	s.last = 0
	s.passed = [false, false]
	s.undo_stack = []


func _hint_and_news(s: Node) -> void:
	s.qa_reset(12, 1)
	s.QA.auto(s, func() -> bool: return s.phase == "peg" and s.my_turn())
	s.teach = true
	s.news = ["Computer: %s +2" % R.name_card(17)]
	var text: String = s.status_text()
	expect(text.contains(R.name_card(17)) and text.contains("Hint: "), "a hint at every turn keeps the news: %s" % text)
	s.teach = false
	s.hint()
	var why: String = s.why_text
	s.act()
	expect(why != "" and (s.why_text == why or s.phase == "discard"), "the reason for the last hint can still be read after the card is played")


func _sheet_pauses(s: Node) -> void:
	s.reduced_motion = false
	s.motion.reduced_motion = false
	s.qa_reset(3, 1)
	s.scores = [119, 40]
	s.before = [110, 38]
	_end_of_play(s)
	var games: int = s.record()["played"]
	expect(s.winner() == 0 and s.phase == "counted", "you count out")
	expect(s.matches_played == games + 1, "the match is recorded, and the menu does not show it yet")
	s.sheets.open_menu()
	await create_timer(s.COUNT_STEP_S + 0.4).timeout
	expect(s.count_index == 0, "the count waits behind the menu")
	while s.count_index < s.count_steps.size():
		s._reveal_next()
	await create_timer(s.WIN_SHEET_S + 0.2).timeout
	expect(s.sheets.page == "menu", "the open menu is left alone")
	s.sheets.close_sheets()
	await create_timer(0.6).timeout
	expect(s.sheets.page == "win", "the result comes once the menu is closed")
	expect(s.record()["played"] == games + 1, "now the menu counts the match")
	s.sheets.close_sheets()


## Your hand is worth 12 (7 8 8 8 with a 6 to come would be more): enough for 121 from 119.
func _end_of_play(s: Node) -> void:
	s.phase = "peg"
	s.hands = [[], []]
	s.kept = [[6, 7, 20, 33], [0, 14, 28, 42]]
	s.crib = [1, 15, 29, 43]
	s.starter = 47
	s.count_round()


func _names(s: Node) -> void:
	s.set_language("de")
	s.sheets.close_sheets()
	s.qa_reset(7)
	for c in s.hands[0]:
		var f: Control = s.face(c)
		f._update_name()
		expect(f.accessibility_name == R.name_card(c) and not f.accessibility_name.contains(" of "), "a card is named in German: %s" % f.accessibility_name)
	for c in s.hands[1]:
		var f: Control = s.face(c)
		f._update_name()
		expect(f.accessibility_name == "Hand des Computers", "a hidden card gives nothing away: %s" % f.accessibility_name)
	s.set_language("en")
