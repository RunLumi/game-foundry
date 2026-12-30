extends SceneTree
## The "?" sheet (scripts/help_sheet.gd): three illustrated steps, a drawing for every key mark, no
## paragraph over 25 words, "Why?" only after a real hint, one tap closes it and gives focus back to the
## "?" button. The play screen keeps its sentence within 14 words in every state (every room's opening,
## a selected piece, a piece with no room to move, hint 1, hint 2, cleared, moves so far), and the
## visible text with the sheet closed stays within 30 words. Prints checks=N failures=M; exits 1 on any
## failure.

const Save = preload("res://scripts/save.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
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


func _sentence_words(scene: Node) -> int:
	return _words(scene.sentence.text)


func _run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _frames(6)
	scene.instant = true
	await test_sheet_contents(scene)
	await test_why_after_hint(scene)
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
	expect(sheet.find_child("WhyLabel", true, false) == null, "no Why? before a hint")
	var close := sheet.find_child("CloseButton", true, false) as Button
	expect(close != null, "the sheet has a Close button")
	close.pressed.emit()
	await _frames(3)
	expect(scene.sheet_layer.get_child_count() == 0, "one tap closes the sheet")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")


func test_why_after_hint(scene: Node) -> void:
	scene.open_room(36, true)
	scene.sheets.open_help()
	await _frames(3)
	expect(scene.sheets.help_sheet().find_child("WhyLabel", true, false) == null, "still no Why? on a room with no hint given")
	scene.sheets.close_sheets()
	scene.on_hint()
	scene.sheets.open_help()
	await _frames(3)
	var why := scene.sheets.help_sheet().find_child("WhyLabel", true, false) as Label
	expect(why != null, "Why? shows after a hint")
	expect(why != null and _words(why.text) <= MAX_PARAGRAPH, "the Why? paragraph is short")
	scene.sheets.close_sheets()


func test_sentence_states(scene: Node) -> void:
	scene.sheets.close_sheets()
	var worst := 0
	for i in R.count():
		scene.open_room(i, true)
		worst = maxi(worst, _sentence_words(scene))
	expect(worst <= MAX_SENTENCE, "the opening sentence of every room is at most 14 words (most %d)" % worst)

	var found := _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.size() >= 2)
	scene.open_room(found[0], true)
	scene.board.pieces[found[1]].pressed.emit()
	expect(scene.sel == found[1] and _sentence_words(scene) <= MAX_SENTENCE, "a selected piece: %d words" % _sentence_words(scene))

	var stuck := _find(func(_r, _p, _k, reach: PackedInt32Array) -> bool: return reach.is_empty())
	scene.open_room(stuck[0], true)
	scene.board.pieces[stuck[1]].pressed.emit()
	expect(scene.sentence.text.contains("no room to move") and _sentence_words(scene) <= MAX_SENTENCE, "no room to move: %d words" % _sentence_words(scene))

	scene.open_room(36, true)
	scene.on_hint()
	expect(_sentence_words(scene) <= MAX_SENTENCE, "hint 1: %d words" % _sentence_words(scene))
	scene.on_hint()
	expect(_sentence_words(scene) <= MAX_SENTENCE, "hint 2: %d words" % _sentence_words(scene))
	var nx: Dictionary = Guide.next(scene.room, scene.pos)
	scene.move(int(nx["piece"]), int(nx["to"]))
	expect(_sentence_words(scene) <= MAX_SENTENCE, "moves so far: %d words (%s)" % [_sentence_words(scene), scene.sentence.text])
	expect(scene.sentence.text == "Moves so far: 1", "after one move the sentence counts it")

	scene.open_room(0, true)
	var steps := 0
	while not scene.cleared() and steps < 200:
		var step: Dictionary = Guide.next(scene.room, scene.pos)
		if step.is_empty():
			break
		scene.move(int(step["piece"]), int(step["to"]))
		steps += 1
	expect(scene.cleared() and _sentence_words(scene) <= MAX_SENTENCE, "cleared: %d words (%s)" % [_sentence_words(scene), scene.sentence.text])
	scene.open_room(0, true)


func _find(pred: Callable) -> Array:
	for i in R.count():
		var r: Dictionary = R.room(i)
		var pos: PackedInt32Array = r["start"]
		for piece in pos.size():
			if pred.call(r, pos, piece, R.reach(r, pos, piece)):
				return [i, piece]
	return []


func test_visible_words(scene: Node) -> void:
	scene.open_room(0, true)
	await _frames(2)
	var launch := _visible_words(scene)
	expect(launch <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (launch %d)" % launch)
	scene.open_room(36, true)
	scene.on_hint()
	scene.on_hint()
	await _frames(2)
	var hinted := _visible_words(scene)
	expect(hinted <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (hint %d)" % hinted)
	scene.open_room(0, true)
	var steps := 0
	while not scene.cleared() and steps < 200:
		var nx: Dictionary = Guide.next(scene.room, scene.pos)
		if nx.is_empty():
			break
		scene.move(int(nx["piece"]), int(nx["to"]))
		steps += 1
	await _frames(2)
	var cleared := _visible_words(scene)
	expect(cleared <= MAX_VISIBLE, "the play screen shows at most 30 words with the sheet closed (cleared %d)" % cleared)
	print("visible words: launch %d, hint %d, cleared %d" % [launch, hinted, cleared])
