extends SceneTree
## The "?" button and the Conductor's card: the button exists and is large enough, the card opens,
## shows three drawn steps, explains every mark the board uses and the last hint, closes with
## one tap and gives the focus back. With the card closed the play screen stays inside its
## text budget. Prints checks=N failures=M.
const Save = preload("res://scripts/save.gd")
const PageArt = preload("res://scripts/page_art.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
## Words on the play screen: one status line and the button labels.
const BUDGET_WORDS := 24
const BUDGET_CONTROLS := 3
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _texts(main: Node) -> Array:
	var out: Array = []
	for node in main.stage.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and (node as Control).is_visible_in_tree() and str(node.get("text")).strip_edges() != "":
			out.append(str(node.get("text")))
	return out


func _words(texts: Array) -> int:
	var n := 0
	for t: String in texts:
		n += t.split(" ", false).size()
	return n


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var main := _scene()
	for i in 4: await process_frame
	var help: Control = main.pages["help"]
	var b: Button = main.stage.help_btn
	expect(b != null and b.is_visible_in_tree() and not b.disabled, "the ? button is on the play screen")
	expect(b.accessibility_name == "Help", "its accessibility name is Help")
	expect(b.size.x >= 44.0 and b.size.y >= 44.0, "it is at least 44 px (%s)" % b.size)
	expect(b.get_global_rect().end.x > root.get_visible_rect().size.x - 80.0 and b.get_global_rect().position.y < 80.0, "it sits in the top right corner")
	# The text budget, at launch (coach line) and in the middle of a bout.
	var launch := _texts(main)
	expect(launch.size() <= BUDGET_CONTROLS and _words(launch) <= BUDGET_WORDS, "launch: %d words in %d places (%s)" % [_words(launch), launch.size(), str(launch)])
	main.qa_mode("mid")
	var mid := _texts(main)
	expect(mid.size() <= 2 and _words(mid) <= 12, "mid-bout: %d words in %d places (%s)" % [_words(mid), mid.size(), str(mid)])
	print("words: launch=%d mid=%d" % [_words(launch), _words(mid)])
	expect(not help.visible, "the card is closed until asked for")
	# Open.
	b.grab_focus()
	b.pressed.emit()
	for i in 2: await process_frame
	expect(help.visible, "the ? button opens the Conductor's card")
	for n in 3:
		var step := help.find_child("Step%d" % (n + 1), true, false) as Control
		expect(step != null and step.is_visible_in_tree() and step.custom_minimum_size.y >= 40.0, "step %d is drawn" % (n + 1))
	expect(help.STEPS.size() == 3, "three steps")
	for mark in PageArt.MARKS:
		var row := help.find_child("Mark_" + str(mark[0]), true, false) as Control
		var ok := row != null and row.is_visible_in_tree()
		var words := ""
		var drawn := false
		if ok:
			for child in row.get_children():
				if child is Label:
					words = (child as Label).text
				elif child.get("kind") == "mark" and child.data.get("id") == mark[0]:
					drawn = true
		expect(ok and drawn and words.length() > 12, "the key explains the mark '%s'" % mark[0])
	# Every mark the board can draw is in the key.
	var ids: Array = PageArt.MARKS.map(func(m: Array) -> String: return m[0])
	for used in ["sword", "shield", "count", "empty_glass", "deck", "trump", "pile", "raised", "dimmed", "place", "lamp_on", "tea", "hint", "last", "ticket", "punch", "epaulette"]:
		expect(ids.has(used), "the board mark '%s' has a key entry" % used)
	var why := help.find_child("WhyText", true, false) as Label
	expect(why != null and why.text.length() > 10, "Why? says something before any hint")
	# Close: one tap, and the focus goes back to the ? button.
	help.close_btn.pressed.emit()
	for i in 2: await process_frame
	expect(not help.visible, "one tap closes the card")
	expect(root.gui_get_focus_owner() == b, "the focus is back on the ? button")
	# Why? after a hint.
	main.tap_hint()
	var hint: Dictionary = main.data["hint"]
	expect(not hint.is_empty() and str(hint["why"]).begins_with("why_"), "a hint leaves its reason behind")
	expect(main.stage.status.text == Words.why(hint), "the hint's sentence is on the status line")
	b.pressed.emit()
	for i in 2: await process_frame
	expect(why.text == Words.why(hint), "Why? gives the last hint's reason in one sentence")
	var cards := help.find_child("WhyCards", true, false) as Control
	expect(cards != null and ((hint["cards"] as Array).is_empty() or cards.custom_minimum_size.y > 0.0), "and shows the cards it is about")
	# The marks are named by their own sentence, not by an internal word.
	for mark in PageArt.MARKS:
		var row := help.find_child("Mark_" + str(mark[0]), true, false) as Control
		for child in row.get_children():
			if child.get("kind") == "mark":
				expect((child as Control).accessibility_name == str(mark[1]) and (child as Control).accessibility_name != str(mark[0]), "the mark '%s' is named by its sentence (%s)" % [mark[0], (child as Control).accessibility_name])
	# The limit is told as the switch stands, and says which bout it means.
	var limit := help.find_child("LimitText", true, false) as Label
	expect(bool(main.data["opts"]["first_five"]) and limit.text.contains("five in the first bout of a hand, beaten or taken"), "switch on: the help says five in the first bout of a hand, beaten or taken (%s)" % limit.text)
	help.close()
	main.set_opt("first_five", false)
	main.open_page("help", b)
	for i in 2: await process_frame
	expect(not limit.text.contains("five") and limit.text.contains("six attack cards"), "switch off: the help no longer says five (%s)" % limit.text)
	for node in help.find_children("*", "Label", true, false):
		expect(not (node as Label).text.contains("five in the first bout") or node == limit, "no other line promises five cards")
	help.close()
	main.set_opt("first_five", true)
	main.open_page("help", b)
	for i in 2: await process_frame
	expect(limit.text == help.LIMIT_FIVE, "switch on again: the help says five again")
	# Notes from the conductor: this build has no way to send one, so nothing offers them.
	var ticket: Control = main.pages["ticket"]
	var to_ticket := help.find_child("ToTicketButton", true, false) as Button
	expect(not Engine.has_singleton("LocalNotifications") and not main.notes_available(), "a desktop run has no notification bridge")
	expect(not to_ticket.text.contains("reminders"), "without the bridge the card does not promise reminders (%s)" % to_ticket.text)
	to_ticket.pressed.emit()
	for i in 2: await process_frame
	expect(not help.visible and ticket.visible, "the card leads to the Ticket")
	for n in ["Notes", "NudgeOpenToggle", "NudgeStationToggle"]:
		expect(not (ticket.find_child(n, true, false) as Control).is_visible_in_tree(), "without the bridge the Ticket does not show %s" % n)
	var promised := 0
	for node in ticket.find_children("*", "Label", true, false):
		if (node as Control).is_visible_in_tree() and ((node as Label).text.contains("conductor") or (node as Label).text.contains("21:00")):
			promised += 1
	expect(promised == 0, "and no line about notes is left on it")
	expect(not main.may_ask_nudge(), "and the permission question is not asked")
	ticket.close()
	# With the bridge (a flag stands in for it here) the section is there, two taps from the card.
	main.nudges.force_available = true
	main.open_page("help", b)
	for i in 2: await process_frame
	expect(to_ticket.text.contains("reminders"), "with the bridge the card's button says reminders")
	to_ticket.pressed.emit()
	for i in 2: await process_frame
	for n in ["Notes", "NudgeOpenToggle", "NudgeStationToggle"]:
		expect((ticket.find_child(n, true, false) as Control).is_visible_in_tree(), "with the bridge the Ticket shows %s" % n)
	ticket.close()
	# The question itself: only with the bridge, after a hand that was not lost.
	main.qa_mode("win")
	expect(main.may_ask_nudge(), "with the bridge the question is asked after a hand that was not lost")
	main.open_page("arrival", main.stage.main_btn)
	for i in 2: await process_frame
	expect((main.pages["arrival"].find_child("NudgeAsk", true, false) as Control).is_visible_in_tree(), "and Arrival shows it")
	main.nudges.force_available = false
	main.pages["arrival"].refresh()
	expect(not main.may_ask_nudge() and not (main.pages["arrival"].find_child("NudgeAsk", true, false) as Control).is_visible_in_tree(), "without the bridge Arrival does not ask")
	main.pages["arrival"].close()
	main.queue_free()
	await process_frame
	Save.clear()
	_done()
