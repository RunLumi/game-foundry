extends SceneTree
## The "?" sheet (scripts/help_sheet.gd): four illustrated steps, one drawing for every key row, no paragraph over
## 25 words, one tap closes it and gives focus back to the "?" button. The play screen keeps its sentence within 14
## words in every state words.gd can say, and all visible text within 30. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Combo = preload("res://scripts/combo.gd")

const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 14
const MAX_VISIBLE := 30  # the names on doors and signs come on top, they are drawn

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
	test_drawings()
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
	expect(sheet.get_tree().get_nodes_in_group("help_five").size() == 5, "every play of five")
	expect(sheet.get_tree().get_nodes_in_group("help_house").size() == 3, "and the house rules in force")
	for group in ["help_step", "help_key", "help_five", "help_house"]:
		var kinds: Array = HelpSheet.STEPS if group == "help_step" else HelpSheet.KEY if group == "help_key" else HelpSheet.FIVES if group == "help_five" else HelpSheet.HOUSE[scene.game.rules]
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
	for state in ["first", "begin", "manila", "mid", "pair", "five", "triple", "stuck", "lead", "bell", "wait", "hint", "hintfive", "ways", "refused", "picked", "won", "lost", "end"]:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		_say(state, scene)
	scene.qa_mode("mid")
	for said in ["out", "free", "bell", "high", "five", "cheap", "low", "pass 60", "nothing", "tried 60 31"]:
		scene.said = said
		scene.render()
		_say(said, scene)
	for table in [Words.BEAT, Words.SIZE, Words.BEGIN, Words.FIRST]:
		for line in table.values():
			_say("table", scene, line)
	expect(scene.game.rules == "hk", "Hong Kong rules on the table")
	scene.qa_mode("manila")
	scene.sheets.open_help()
	var drawn: Array = scene.sheets.help_sheet().find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() == HelpArt).map(func(c: Node) -> String: return c.kind)
	expect("order_manila" in drawn and not "order_hk" in drawn, "the sheet explains the rules that are in force")
	scene.sheets.close_sheets()


## The cards drawn in the sheet are what the line beside them says.
func test_drawings() -> void:
	var want := {"five_straight": ["hk", Combo.STRAIGHT], "five_flush": ["hk", Combo.FLUSH], "five_full": ["hk", Combo.FULL], "five_quads": ["hk", Combo.QUADS], "five_royal": ["hk", Combo.ROYAL],
		"flush_hk": ["hk", Combo.FLUSH], "flush_manila": ["manila", Combo.FLUSH], "wheel": ["hk", Combo.STRAIGHT], "broadway": ["manila", Combo.STRAIGHT]}
	for kind in want:
		var rules: String = want[kind][0]
		var cards: Array = HelpArt.ROWS[kind].map(func(f: int) -> int: return range(52).filter(func(c: int) -> bool: return Combo.face(c, rules) == f)[0])
		var r := Combo.read(cards, rules)
		expect(not r.is_empty() and r[0] == want[kind][1], "the drawing of %s is one" % kind)
	for rules in ["hk", "manila"]:
		var falling: Array = HelpArt.ROWS["order_" + rules].map(func(f: int) -> int: return range(52).filter(func(c: int) -> bool: return Combo.face(c, rules) == f)[0])
		expect(range(1, 4).all(func(i: int) -> bool: return falling[i] == falling[i - 1] - 1), "the order of the suits, highest first: " + rules)


func test_visible_words(scene: Node) -> void:
	var seen: Array[String] = []
	for state in ["first", "mid", "five", "hint", "refused", "won", "lost"]:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		await _frames(2)
		var n := _visible_words(scene)
		seen.append("%s %d" % [state, n])
		expect(n <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (%s %d)" % [state, n])
	print("visible words: %s" % ", ".join(seen))
