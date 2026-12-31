extends SceneTree
## The "?" sheet (scripts/help_sheet.gd): three illustrated steps, one drawing for every key row, no
## paragraph over 25 words, one tap closes it and gives focus back to the "?" button. There is no hint in
## this game, so there is no "Why?" to check. The play screen keeps its sentence within 14 words in every
## state words.gd can say (first launch, waiting, live, goals for each side, won first time, won again,
## lost once, lost twice, the two-player versions, replay), and the visible text with the sheets closed
## stays within 30 words at launch, in play, after a goal and after a win. Prints checks=N failures=M;
## exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 14
const MAX_VISIBLE := 30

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
		push_error("help sheet test watchdog")
		quit(1))
	call_deferred("_run")


func _words(text: String) -> int:
	return text.split(" ", false).size()


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


## Every label in the sheet is a short paragraph.
func _long_labels(sheet: Node) -> Array[String]:
	var out: Array[String] = []
	for node in sheet.find_children("*", "Label", true, false):
		if _words((node as Label).text) > MAX_PARAGRAPH:
			out.append((node as Label).text.left(40))
	return out


## Words of text the player can see on the play screen, with the sheets closed.
func _visible_words(scene: Node) -> int:
	var n := 0
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(c):
			continue
		if c is Label:
			n += _words((c as Label).text)
		elif c is BaseButton:
			n += _words((c as BaseButton).text)
	return n


func _say(label: String, scene: Node, text: String = "") -> void:
	var said: String = text if text != "" else scene.sentence.text
	var n := _words(said)
	expect(n <= MAX_SENTENCE, "%s: the sentence is at most 14 words (%d): %s" % [label, n, said])


func _run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames(6)
	scene.instant = true
	await test_sheet_contents(scene)
	await test_sentence_states(scene)
	await test_visible_words(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_sheet_contents(scene: Node) -> void:
	scene.sheets.open_help()
	await _frames(4)
	var sheet: Node = scene.sheets.help_sheet()
	expect(sheet != null and sheet.name == "HelpSheet", "the ? button opens the help sheet")
	expect(sheet.get_tree().get_nodes_in_group("help_step").size() == HelpSheet.STEPS.size(), "the sheet has three illustrated steps")
	expect(sheet.get_tree().get_nodes_in_group("help_key").size() == HelpSheet.KEY.size(), "the key lists every mark on the board (%d)" % HelpSheet.KEY.size())
	for group in ["help_step", "help_key"]:
		var kinds: Array = HelpSheet.STEPS if group == "help_step" else HelpSheet.KEY
		var rows: Array = sheet.get_tree().get_nodes_in_group(group)
		for row in rows:
			var arts: Array = []
			for c in (row as Node).find_children("*", "Control", true, false):
				if c.get_script() == HelpArt:
					arts.append(c)
			expect(arts.size() == 1, "every %s row has exactly one drawing" % group)
			if arts.size() == 1:
				var idx: int = rows.find(row)
				var art: HelpArt = arts[0]
				expect(art.kind == kinds[idx][0], "%s %d is drawn as %s" % [group, idx, kinds[idx][0]])
				expect(art.size.x > 0 and art.size.y > 0 and not art.pal.is_empty(), "%s %s has a drawing with a size and colours" % [group, art.kind])
	expect(_long_labels(sheet).is_empty(), "no paragraph is over 25 words: %s" % str(_long_labels(sheet)))
	expect(sheet.find_child("WhyLabel", true, false) == null, "there is no Why? in this game")
	var close := sheet.find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")


## Every state the sentence can show, on the one-player and two-player tables.
func test_sentence_states(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.open_table(0, false, true)
	_say("first launch", scene)
	scene.data["finished"] = 1
	scene.render()
	_say("waiting, a game played before", scene)
	scene.qa_mode("wait")
	_say("waiting after a rally", scene)
	scene.qa_mode("mid")
	_say("in play", scene)
	scene.qa_mode("goal")
	for side in [0, 1]:
		scene.said = Words.goal(scene, side)
		scene.render()
		_say("goal for side %d (one player)" % side, scene)
	scene.said = ""
	scene.qa_mode("goal")
	scene.on_replay()
	_say("replay", scene)
	scene.end_replay()

	scene.qa_mode("win")
	scene.first_lamp = true
	scene.render()
	_say("won first time", scene)
	scene.first_lamp = false
	scene.render()
	_say("won again", scene)
	scene.losses = 1
	scene.render()
	_say("lost once", scene)
	scene.losses = 2
	scene.data["help_near"] = 0
	scene.render()
	_say("lost twice, no helping hand yet", scene)
	scene.data["help_near"] = 2
	scene.render()
	_say("lost twice, helping hand already on", scene)

	scene.open_table(0, true, true)
	_say("two players, opening", scene)
	scene.qa_mode("two")
	_say("two players, in play", scene)
	for side in [0, 1]:
		scene.said = Words.goal(scene, side)
		scene.render()
		_say("goal for side %d (two players)" % side, scene)
	scene.said = ""
	scene.qa_mode("win")
	scene.render()
	_say("two players, finished", scene)
	scene.open_table(0, false, true)


func test_visible_words(scene: Node) -> void:
	scene.sheets.close_sheets()
	scene.open_table(0, false, true)
	await _frames(2)
	var launch := _visible_words(scene)
	expect(launch <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (launch %d)" % launch)
	scene.qa_mode("mid")
	await _frames(2)
	var playing := _visible_words(scene)
	expect(playing <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (in play %d)" % playing)
	scene.qa_mode("goal")
	await _frames(2)
	var goal := _visible_words(scene)
	expect(goal <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (after a goal %d)" % goal)
	scene.qa_mode("win")
	await _frames(2)
	var won := _visible_words(scene)
	expect(won <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (after a win %d)" % won)
	print("visible words: launch %d, in play %d, after a goal %d, after a win %d" % [launch, playing, goal, won])
	scene.open_table(0, false, true)
