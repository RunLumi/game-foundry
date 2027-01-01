extends SceneTree
## The "?" sheet (scripts/help_sheet.gd): the "?" button is on the play screen and opens it; five illustrated steps,
## one drawing for every key row, and every kind of drawing is really drawn, in both looks; a key row for every
## icon and mark on the screen (the four drawn buttons, the tool switch, the wind, a number that is met or over, the
## game's dot, the player's mark, floor that is shut in); "Why?" only after the hint has named a square with its
## reason (room, wind, ahead, answer) or something to take away (take, unmark); no paragraph over 25 words; one tap closes
## it and gives focus back to the "?" button. The play screen keeps its sentence within 14 words in every state
## and for every sentence words.gd can say, and all visible text within 30. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const Boards = preload("res://scripts/boards.gd")
const Board = preload("res://scripts/board.gd")
const Palette = preload("res://scripts/palette.gd")
const Tray = preload("res://scripts/tray.gd")
const I18n = preload("res://scripts/i18n.gd")

const STATES := ["first", "mid", "big", "marks", "shut", "over", "refused", "look", "why", "take", "done", "done1"]
## What the key must explain: the drawn buttons, the tool switch beside them, and the marks on the board.
const ICONS := ["hint", "undo", "clear", "boards", "switch", "wind", "number_met", "number_over", "dot", "mark", "shut"]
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
	await test_every_icon(scene)
	await test_every_drawing()
	await test_why(scene)
	await test_sentence_states(scene)
	await test_visible_words(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_sheet_contents(scene: Node) -> void:
	var q: Button = scene.help_btn
	expect(q != null and q.text == "?" and q.is_visible_in_tree() and not q.disabled and q.accessibility_name == "Help", "the play screen has a ? button")
	expect(q.size.x >= 44.0 and q.size.y >= 44.0, "large enough to hit (%s)" % str(q.size))
	expect(scene.sheets.help_sheet() == null and scene.sheet_layer.get_child_count() == 0, "no sheet is open at first")
	q.pressed.emit()
	await _frames(4)
	var sheet: Node = scene.sheets.help_sheet()
	expect(sheet != null and sheet.name == "HelpSheet" and scene.sheets.open_name == "HelpSheet", "the ? button opens the help sheet")
	expect(HelpSheet.STEPS.size() == 5 and sheet.get_tree().get_nodes_in_group("help_step").size() == HelpSheet.STEPS.size(), "the sheet has five illustrated steps")
	expect(sheet.get_tree().get_nodes_in_group("help_key").size() == HelpSheet.KEY.size(), "the key lists every mark on the screen (%d)" % HelpSheet.KEY.size())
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
			var lines: Array = (row as Node).find_children("*", "Label", true, false)
			expect(lines.size() == 1 and (lines[0] as Label).text == kinds[rows.find(row)][1], "every %s row has its line beside the drawing" % group)
	var shown: Array = sheet.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	for note in HelpSheet.NOTES:
		expect(shown.has(note), "the sheet says: %s" % note)
	expect(shown.has("How to play") and shown.has("Key") and not shown.has("Why?"), "with its headings, and no Why? when no hint was asked")
	expect(_long_labels(sheet).is_empty(), "no paragraph is over 25 words: %s" % str(_long_labels(sheet)))
	for table in [HelpSheet.STEPS.map(func(r: Array) -> String: return r[1]), HelpSheet.KEY.map(func(r: Array) -> String: return r[1]), HelpSheet.NOTES, HelpSheet.WHY.values()]:
		for line in table:
			expect(_words(line) <= MAX_PARAGRAPH and _words(line) >= 3, "a paragraph of the sheet: %d words: %s" % [_words(line), line])
	var close := sheet.find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0 and scene.sheets.help_sheet() == null and scene.sheets.open_name == "", "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")
	expect(scene.index == 0 and scene.own.is_empty() and not scene.solved, "and the board is as it was")


## Every icon and mark of the play screen has its row in the key, drawn as it is drawn there.
func test_every_icon(scene: Node) -> void:
	var key: Array = HelpSheet.KEY.map(func(r: Array) -> String: return r[0])
	for icon in ICONS:
		expect(key.count(icon) == 1, "the key explains %s once" % icon)
	var steps: Array = HelpSheet.STEPS.map(func(r: Array) -> String: return r[0])
	expect(steps == ["step_screen", "step_wind", "step_room", "step_apart", "step_floor"], "the steps: a screen, the wind, a room's number, screens apart, the floor in one piece (%s)" % str(steps))
	expect(key.size() == ICONS.size(), "and the key explains nothing that is not there (%s)" % str(key.filter(func(k: String) -> bool: return not k in ICONS)))
	# The buttons that carry a drawing instead of a word.
	var drawn := 0
	for node in scene.find_children("*", "Button", true, false):
		if scene.sheet_layer.is_ancestor_of(node) or scene.board_view.is_ancestor_of(node):
			continue
		var b := node as Button
		if b.get_script() == ToolButton_:
			drawn += 1
			expect(b.text == "" and key.has(b.kind), "the drawn button %s is in the key" % b.kind)
			expect(b.accessibility_name != "", "and has a name for screen readers (%s)" % b.kind)
		elif b.get_script() == Tray:
			expect(b == scene.tray and b.name == "ToolSwitch" and b.text == "" and key.has("switch"), "the tool switch is drawn, and in the key")
			expect(b.accessibility_name == "Tool: screens. Tap to change.", "and has a name for screen readers (%s)" % b.accessibility_name)
		else:
			expect(b.text != "" or not b.is_visible_in_tree() or b == scene.next_btn, "a button without a drawing has words: %s" % b.name)
	expect(drawn == 4 and [scene.hint_btn.kind, scene.undo_btn.kind, scene.clear_btn.kind, scene.boards_btn.kind] == ["hint", "undo", "clear", "boards"], "four drawn buttons: hint, undo, an empty house, all boards (%d)" % drawn)
	expect(scene.tray != null and scene.tray.is_visible_in_tree() and key.has("switch"), "the tool switch beside the tools is in the key")
	# The drawings of the sheet know every kind they are asked for, and the buttons' own drawing is used for them.
	var art_src := FileAccess.get_file_as_string("res://scripts/help_art.gd")
	for kind in key + steps:
		expect(art_src.contains("\"%s\"" % kind), "help_art.gd draws %s" % kind)
	expect(art_src.contains("\"hint\", \"undo\", \"clear\", \"boards\":\n\t\t\tToolButton_.draw_kind("), "the key shows the buttons as the buttons draw themselves")
	var button_src := FileAccess.get_file_as_string("res://scripts/tool_button.gd")
	for kind in ["hint", "undo", "clear", "boards"]:
		expect(button_src.contains("\t\t\"%s\":" % kind), "tool_button.gd draws %s" % kind)
	# The marks on the board in states where they show.
	scene.qa_mode("mid")
	expect(not scene.winds.is_empty() and scene.board_view.winds == scene.winds and key.has("wind"), "wind is on the screen and in the key")
	expect(not scene.plain.is_empty() and scene.board_view.plain == scene.plain and key.has("dot"), "the game's dots are on the screen and in the key")
	scene.qa_mode("shut")
	expect(not scene.shut_in.is_empty() and scene.board_view.shut == scene.shut_in and key.has("shut"), "floor that is shut in is on the screen and in the key")
	scene.qa_mode("over")
	expect(not scene.too_many.is_empty() and scene.board_view.over == scene.too_many and key.has("number_over"), "a room over its number is on the screen and in the key")
	scene.qa_mode("marks")
	expect(scene.own.values().has(Board.MARK) and scene.marking and scene.tray.marking and key.has("mark"), "the player's marks and the mark tool are on the screen and in the key")
	expect(scene.tray.accessibility_name == "Tool: marks for open floor. Tap to change.", "the switch says which tool it is (%s)" % scene.tray.accessibility_name)
	scene.qa_mode("done")
	expect(range(scene.board["rooms"].size()).any(func(r: int) -> bool: return scene.board["rooms"][r]["n"] > 0 and Board.met(scene.board, scene.own, r)) and key.has("number_met"), "a number that is met is on the screen and in the key")
	scene.qa_mode("mid")
	scene.sheets.open_help()
	await _frames(3)
	var sheet: Node = scene.sheets.help_sheet()
	var arts := sheet.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() == HelpArt)
	expect(arts.size() == HelpSheet.STEPS.size() + HelpSheet.KEY.size(), "one drawing for every step and every key row (%d)" % arts.size())
	for a in arts:
		expect(a.pal == scene.pal, "drawn in the colours of the look")
	scene.sheets.close_and_return()
	await _frames(2)


## Every kind of drawing the sheet asks for is really drawn, in both looks, and help_art.gd knows no other kind.
func test_every_drawing() -> void:
	var kinds: Array = HelpSheet.STEPS.map(func(r: Array) -> String: return r[0]) + HelpSheet.KEY.map(func(r: Array) -> String: return r[0])
	var font := load("res://fonts/SofiaSans-Variable.ttf") as Font
	var drawn := {}
	var holder := Control.new()
	root.add_child(holder)
	for look in ["day", "dusk"]:
		for kind in kinds:
			var a := HelpArt.new()
			a.kind = kind
			a.pal = Palette.tokens(look)
			a.font = font
			a.size = Vector2(104, 88)
			a.draw.connect(func() -> void: drawn[look + " " + kind] = true)
			holder.add_child(a)
	await _frames(3)
	for look in ["day", "dusk"]:
		for kind in kinds:
			expect(drawn.has(look + " " + kind), "%s: the drawing %s is drawn" % [look, kind])
	var art_src := FileAccess.get_file_as_string("res://scripts/help_art.gd")
	var known: Array = []
	for m in RegEx.create_from_string("\n\t\t((?:\"[a-z_]+\"(?:, )?)+):").search_all(art_src):
		for name in m.get_string(1).split(", "):
			known.append(name.trim_prefix("\"").trim_suffix("\""))
	known.sort()
	var asked := kinds.duplicate()
	asked.sort()
	expect(known == asked, "help_art.gd draws exactly the kinds the sheet asks for (%s)" % str(known))
	holder.queue_free()
	await _frames(1)


func _why(scene: Node) -> Label:
	return scene.sheet_layer.find_child("WhyLine", true, false) as Label


func _headings(scene: Node) -> Array:
	return scene.sheet_layer.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


## "Why?" explains the last hint once it has named a square with its reason, or something to take away; not
## before, and not after a move.
func test_why(scene: Node) -> void:
	expect(HelpSheet.WHY.keys() == ["room", "wind", "ahead", "answer", "take", "unmark"], "a reason for each thing the hint can name (%s)" % str(HelpSheet.WHY.keys()))
	scene.qa_mode("mid")
	scene.sheets.open_help()
	await _frames(3)
	expect(scene.hint.is_empty() and _why(scene) == null and not _headings(scene).has("Why?"), "no Why? without a hint")
	scene.sheets.close_and_return()
	scene.on_hint()
	expect(scene.said in ["look_room", "look_line", "look"] and scene.hint["level"] == 0, "the first hint only shows where to look (%s)" % scene.said)
	scene.help_btn.pressed.emit()
	await _frames(3)
	expect(_why(scene) == null and not _headings(scene).has("Why?"), "no Why? after the first hint: there is no reason to give yet")
	scene.sheets.close_and_return()
	await _frames(2)
	expect(scene.said.begins_with("look") and not scene.hint.is_empty(), "the hint is still there when the sheet closes")
	scene.on_hint()
	expect(scene.said in ["room", "wind", "ahead", "answer"] and scene.hint["level"] == 1, "the second hint names the square and why (%s)" % scene.said)
	var said: String = scene.said
	scene.help_btn.pressed.emit()
	await _frames(3)
	expect(_headings(scene).has("Why?") and _why(scene) != null and _why(scene).text == HelpSheet.WHY[said], "Why? gives the reason for it: %s" % (_why(scene).text if _why(scene) != null else "nothing"))
	expect(_headings(scene).count("Why?") == 1 and _words(HelpSheet.WHY[said]) <= MAX_PARAGRAPH, "once, and in a short paragraph")
	expect(_long_labels(scene.sheets.help_sheet()).is_empty(), "no paragraph is over 25 words with Why? in the sheet")
	(scene.sheet_layer.find_child("CloseButton", true, false) as Button).pressed.emit()
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0 and scene.help_btn.has_focus(), "it closes back to play, with focus on the ? button")
	expect(scene.said == said and scene.hint["level"] == 1 and not scene.solved, "and the hint is where it was")
	# Every reason for a screen, on whichever board gives it first.
	for want in ["room", "wind", "ahead", "answer"]:
		var found := false
		for i in Boards.count():
			if found:
				break
			scene.qa_reset(i)
			for _k in 90:
				if scene.solved:
					break
				scene.on_hint()
				if scene.said == want:
					found = true
					break
		expect(found and scene.hint.get("level") == 1 and scene.hint.get("why") == want, "the hint can say %s" % want)
		if found:
			scene.sheets.open_help()
			await _frames(3)
			expect(_why(scene) != null and _why(scene).text == HelpSheet.WHY[want], "Why? after %s" % want)
			expect(_long_labels(scene.sheets.help_sheet()).is_empty(), "no paragraph is over 25 words with Why? after %s" % want)
			scene.sheets.close_and_return()
	scene.qa_mode("take")
	expect(scene.said == "take" and scene.hint.get("do") == "take", "a screen in the wrong place is named")
	scene.sheets.open_help()
	await _frames(3)
	expect(_why(scene) != null and _why(scene).text == HelpSheet.WHY["take"], "Why? says why it must go")
	scene.sheets.close_and_return()
	# A mark on a square where a screen belongs.
	scene.qa_mode("mid")
	var wrong := Vector2i(-1, -1)
	for sq in scene.board["answer"]:
		if not scene.own.has(sq):
			wrong = sq
	scene.on_tool()
	scene.on_square(wrong)
	scene.on_tool()
	scene.on_hint()
	expect(scene.own.get(wrong) == Board.MARK and scene.said == "unmark" and scene.hint.get("at") == wrong, "a mark where a screen belongs is named (%s)" % scene.said)
	scene.sheets.open_help()
	await _frames(3)
	expect(_why(scene) != null and _why(scene).text == HelpSheet.WHY["unmark"], "Why? says why the mark is mistaken")
	scene.sheets.close_and_return()
	scene.on_hint()
	expect(not scene.own.has(wrong) and scene.hint.is_empty(), "asked again, the mark is taken away")
	for word in Words.SAID:
		expect(word == "beside" or word.begins_with("look") or HelpSheet.WHY.has(word), "Why? has a line for what the hint says as %s" % word)
	# A move ends the hint, and Why? with it.
	scene.qa_mode("why")
	scene.on_hint()
	expect(scene.hint.is_empty(), "the third asking stands the screen")
	scene.sheets.open_help()
	await _frames(3)
	expect(_why(scene) == null and not _headings(scene).has("Why?"), "no Why? once the screen stands there")
	scene.sheets.close_and_return()
	for state in ["marks", "refused", "shut", "over", "done"]:
		scene.qa_mode(state)
		scene.sheets.open_help()
		await _frames(2)
		expect(_why(scene) == null, "no Why? in state %s" % state)
		scene.sheets.close_and_return()
	await _frames(2)


## Every sentence words.gd can say.
func test_sentence_states(scene: Node) -> void:
	for state in STATES:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		_say(state, scene)
		expect(not scene.sentence.text.is_empty(), "%s: there is a sentence" % state)
	for table in [Words.DONE, Words.SAID.values(), Boards.FIRST]:
		for line in table:
			_say("table", scene, line)
	expect(Words.DONE.size() == 3 and Boards.FIRST.size() == 3 and Words.SAID.size() == 10, "the tables of words.gd and boards.gd as this test knows them")
	# The sentences written out in words.gd's sentence() itself.
	var src := FileAccess.get_file_as_string("res://scripts/words.gd")
	var body := src.get_slice("static func sentence(", 1).get_slice("\nstatic func ", 0)
	var written := RegEx.create_from_string("I18n\\.t\\(\"([^\"]+)\"\\)").search_all(body)
	expect(written.size() >= 3, "sentence() has sentences of its own (%d)" % written.size())
	for m in written:
		_say("words.gd", scene, m.get_string(1).replace("%d", "63"))
	# Every board of every part: its first sentence, with the most winds and rooms to count.
	for i in Boards.count():
		scene.qa_reset(i)
		if i < 4 or i % 30 == 0:
			_say("board %d" % i, scene)
	var said := {}
	for state in STATES:
		scene.qa_mode(state)
		said[scene.sentence.text] = true
	expect(said.size() >= 10, "the states say different things (%d of %d)" % [said.size(), STATES.size()])


func test_visible_words(scene: Node) -> void:
	var seen: Array[String] = []
	for state in STATES:
		scene.qa_mode(state)
		scene.sheets.close_sheets()
		await _frames(2)
		var n := _visible_words(scene)
		seen.append("%s %d" % [state, n])
		expect(n <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (%s %d)" % [state, n])
	print("visible words: %s" % ", ".join(seen))
