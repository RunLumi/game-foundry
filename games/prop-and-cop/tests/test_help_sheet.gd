extends SceneTree
## The "?" sheet (scripts/help_sheet.gd): four illustrated steps, one drawing for every key row, no paragraph over
## 25 words, one tap closes it and gives focus back to the "?" button. The play screen keeps its sentence within 14
## words in every state words.gd can say, and all visible text within 30. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const Hand = preload("res://scripts/hand.gd")
const I18n = preload("res://scripts/i18n.gd")

const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 14
const MAX_VISIBLE := 30  # the names on the plates and tickets come on top, they are drawn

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
			n += _words((c as BaseButton).text) + (_words(c.label) if "label" in c else 0)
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
	expect(sheet.get_tree().get_nodes_in_group("help_step").size() == HelpSheet.STEPS.size(), "the sheet has four illustrated steps")
	expect(sheet.get_tree().get_nodes_in_group("help_key").size() == HelpSheet.KEY.size(), "the key lists every mark on the screen (%d)" % HelpSheet.KEY.size())
	expect(sheet.get_tree().get_nodes_in_group("help_ticket").size() == 6, "and every kind of ticket")
	for group in ["help_step", "help_key", "help_ticket"]:
		var kinds: Array = HelpSheet.STEPS if group == "help_step" else HelpSheet.KEY if group == "help_key" else HelpSheet.TICKETS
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
	var close := sheet.find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")


## Every sentence words.gd can say.
func test_sentence_states(scene: Node) -> void:
	scene.sheets.close_sheets()
	for state in ["first", "bid", "proposed", "overcalled", "alone", "suit", "hintbid", "lead", "mid", "hint", "refused", "peek", "wait", "took", "misere", "open", "made", "lost", "thrown", "end"]:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		_say(state, scene)
	scene.qa_mode("mid")
	for said in ["bid 3 52 60", "bid 7 60 60", "pass", "throw", "suit", "same", "only", "top", "cheap", "side", "under", "lost", "tried 60"]:
		scene.said = said
		scene.render()
		_say(said, scene)
	# Every contract, made and lost.
	for bid in [1, 3, 4, 5, 7, 8]:
		for good in [true, false]:
			for s in 3000:
				var g = Hand.deal(s, 3)
				for b in ([1, 2, 0, 0] if bid == 1 else [bid, 0, 0, 0]):
					g.say(b)
				if g.phase == "suit":
					g.name_trumps(1)
				while g.phase == "play":
					var can: Array = g.legal(g.turn)
					g.play(can[(s + g.plays.size()) % can.size()])
				if (g.decided() == 1) == good or s == 2999:
					scene.game = g
					_say("contract %d" % bid, scene, Words.sentence(scene))
					break


func test_visible_words(scene: Node) -> void:
	var seen: Array[String] = []
	for state in ["first", "bid", "mid", "hint", "refused", "made", "end"]:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		await _frames(2)
		var n := _visible_words(scene)
		seen.append("%s %d" % [state, n])
		expect(n <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (%s %d)" % [state, n])
	print("visible words: %s" % ", ".join(seen))
