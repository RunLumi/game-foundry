extends SceneTree
## The "?" page (scripts/help_page.gd): the "?" button is named Help and is at least 44 pt; the page has three drawn
## steps, a key row with its own drawing for every mark the board can show, and "Why this window?", which repeats
## the hint's sentence only while a hint is showing; no paragraph is over 25 words; one tap on the close button
## closes it and gives focus back to the "?" button. With the page closed, the play screen shows only the sign, one
## sentence of at most 25 words and the words on its buttons. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const HelpPage = preload("res://scripts/help_page.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const STATES := ["first", "mid", "big", "tower", "hint", "astray", "done", "done1", "house1", "house2", "house179", "house179done"]
## Everything the house front itself can show, and every drawn button: each needs a row in the key.
const MARKS := ["lit", "dark", "pot", "ring", "moon", "hint", "undo", "again", "sign"]
const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 25
## The sign ("Harbour Road · 30": 4), the sentence (25), "?" (1) and the main button ("Next house": 2).
const MAX_VISIBLE := 32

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


## Every label in the page is a short paragraph.
func _long_labels(page: Node) -> Array[String]:
	var out: Array[String] = []
	for node in page.find_children("*", "Label", true, false):
		if _words((node as Label).text) > MAX_PARAGRAPH:
			out.append((node as Label).text.left(40))
	return out


func _page(scene: Node) -> Node:
	return scene.page_layer.find_child("HelpPage", true, false)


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
	await test_button(scene)
	await test_page_contents(scene)
	await test_why_now(scene)
	test_sentences(scene)
	await test_visible_words(scene)
	scene.queue_free()
	await process_frame
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_button(scene: Node) -> void:
	var b: Button = scene.help_btn
	expect(b != null and b.is_visible_in_tree() and b.text == "?", "the play screen has a ? button")
	expect(b.accessibility_name == "Help", "it is named Help for a screen reader (%s)" % b.accessibility_name)
	expect(b.size.x >= 44.0 and b.size.y >= 44.0, "it is at least 44 pt (%.0f x %.0f)" % [b.size.x, b.size.y])
	expect(not b.disabled and b.focus_mode == Control.FOCUS_ALL, "it can be pressed and reached with the keyboard")
	b.pressed.emit()
	await _frames(4)
	expect(scene.pages.open_name == "HelpPage" and _page(scene) != null, "pressing it opens the help page")
	expect(scene.pages.help_root == _page(scene), "and the page is the one pages.gd knows")
	scene.pages.close()


func test_page_contents(scene: Node) -> void:
	scene.pages.open_help()
	await _frames(4)
	var page: Node = _page(scene)
	expect(page != null and page.name == "HelpPage", "the help page opens")
	if page == null:
		return
	expect(HelpPage.STEPS.size() == 3 and get_nodes_in_group("help_step").size() == 3, "the page has three illustrated steps (%d)" % get_nodes_in_group("help_step").size())
	expect(get_nodes_in_group("help_key").size() == HelpPage.KEY.size(), "the key has a row for every entry (%d)" % HelpPage.KEY.size())
	var keyed: Array = HelpPage.KEY.map(func(row: Array) -> String: return row[0])
	for mark in MARKS:
		expect(mark in keyed, "the key explains the mark \"%s\"" % mark)
	var art_source := FileAccess.get_file_as_string("res://scripts/help_art.gd")
	for group in ["help_step", "help_key"]:
		var kinds: Array = HelpPage.STEPS if group == "help_step" else HelpPage.KEY
		var rows: Array = get_nodes_in_group(group)
		for row in rows:
			expect(page.is_ancestor_of(row), "every %s row is on the page" % group)
			var arts: Array = []
			var lines: Array = []
			for c in (row as Node).find_children("*", "Control", true, false):
				if c.get_script() == HelpArt:
					arts.append(c)
				elif c is Label:
					lines.append(c)
			expect(arts.size() == 1, "every %s row has exactly one drawing" % group)
			expect(lines.size() == 1, "and exactly one line of words")
			if arts.size() == 1 and lines.size() == 1:
				var idx: int = rows.find(row)
				var art: HelpArt = arts[0]
				expect(art.kind == kinds[idx][0], "%s %d is drawn as %s" % [group, idx, kinds[idx][0]])
				expect(art.size.x > 0 and art.size.y > 0 and not art.pal.is_empty(), "%s %s has a drawing with a size and colours" % [group, art.kind])
				expect(art_source.contains("\"%s\":" % art.kind), "help_art.gd knows how to draw %s" % art.kind)
				expect((lines[0] as Label).text == kinds[idx][1] and (lines[0] as Label).text.length() > 8, "%s %d says: %s" % [group, idx, kinds[idx][1]])
	var why := page.find_child("WhyHeading", true, false) as Label
	expect(why != null and why.text == "Why this window?", "the page has the part \"Why this window?\"")
	var reasons: Array = get_nodes_in_group("help_why")
	expect(reasons.size() == HelpPage.WHY.size() and reasons.size() >= 2, "with its reasons (%d)" % reasons.size())
	for i in reasons.size():
		expect(page.is_ancestor_of(reasons[i]) and (reasons[i] as Label).text == HelpPage.WHY[i], "reason %d is on the page" % i)
		expect((reasons[i] as Label).get_index() > why.get_index(), "reason %d stands under its heading" % i)
	expect(page.find_child("WhyNow", true, false) == null, "with no hint showing, the page does not repeat one")
	expect(_long_labels(page).is_empty(), "no paragraph is over 25 words: %s" % str(_long_labels(page)))
	for table in [HelpPage.STEPS.map(func(r: Array) -> String: return r[1]), HelpPage.KEY.map(func(r: Array) -> String: return r[1]), HelpPage.WHY, HelpPage.NOTES]:
		for line in table:
			expect(_words(line) <= MAX_PARAGRAPH, "at most 25 words: %s" % line)
	var hbar := false
	for sc in scene.page_layer.find_children("*", "ScrollContainer", true, false):
		hbar = hbar or (sc as ScrollContainer).get_h_scroll_bar().visible
	expect(not hbar, "the page does not scroll sideways")
	var close := scene.page_layer.find_child("CloseButton", true, false) as Button
	expect(close != null and close.accessibility_name == "Close", "the page has a close button, named for a screen reader")
	expect(close.size.x >= 44.0 and close.size.y >= 44.0, "of at least 44 pt (%.0f x %.0f)" % [close.size.x, close.size.y])
	expect(close.has_focus(), "focus starts on it")
	expect(scene.house_view.buttons[0].get_focus_mode_with_override() == Control.FOCUS_NONE, "and cannot wander to the house under the page")
	close.pressed.emit()
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.pages.open_name == "", "one tap closes the page")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")
	expect(scene.house_view.buttons[0].get_focus_mode_with_override() == Control.FOCUS_ALL, "and the house can be reached again")
	expect(get_nodes_in_group("help_step").is_empty() or get_nodes_in_group("help_step").all(func(n: Node) -> bool: return n.is_queued_for_deletion()), "nothing of the page is left")
	# The button at the foot does the same.
	scene.pages.open_help()
	await _frames(4)
	var below := _page(scene).find_child("CloseBelow", true, false) as Button
	expect(below != null and below.text == "Close", "there is a second Close at the foot of the page")
	below.pressed.emit()
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.help_btn.has_focus(), "which closes it and gives focus back too")


## "Why this window?" repeats the hint's own sentence, and only while the hint is showing.
func test_why_now(scene: Node) -> void:
	scene.qa_mode("hint")
	expect(scene.ring >= 0, "a hint is showing")
	var said: String = scene.sentence.text
	scene.help_btn.pressed.emit()
	await _frames(4)
	var now := _page(scene).find_child("WhyNow", true, false) as Label
	expect(now != null and now.text == said and said == Words.HINT % scene.ring_left, "while a hint shows, the page repeats its sentence: %s" % said)
	expect(now != null and now.get_index() == _page(scene).find_child("WhyHeading", true, false).get_index() + 1, "directly under \"Why this window?\"")
	scene.page_layer.find_child("CloseButton", true, false).pressed.emit()
	await _frames(3)
	expect(scene.ring >= 0 and scene.sentence.text == said, "closing the page leaves the hint standing")
	scene.qa_mode("astray")
	scene.pages.open_help()
	await _frames(3)
	now = _page(scene).find_child("WhyNow", true, false) as Label
	expect(now != null and now.text == Words.HINT_BACK, "for a press to no purpose it says so")
	scene.pages.close()
	for state in ["mid", "done", "first"]:
		scene.qa_mode(state)
		scene.pages.open_help()
		await _frames(3)
		expect(_page(scene).find_child("WhyNow", true, false) == null, "%s: no hint showing, nothing repeated" % state)
		scene.pages.close()


## Every sentence words.gd can say, at its longest.
func test_sentences(scene: Node) -> void:
	for line in [Words.FIRST, Words.SECOND, Words.GOODNIGHT_FEWEST, Words.GOODNIGHT_HELPED, Words.HINT_BACK,
			Words.COUNT % [9999, 16], Words.GOODNIGHT % [9999, 16], Words.HINT % 16]:
		expect(_words(line) <= MAX_SENTENCE, "at most 25 words (%d): %s" % [_words(line), line])
	var said := {}
	for state in STATES:
		scene.qa_mode(state)
		scene.pages.close()
		said[scene.sentence.text] = true
		expect(_words(scene.sentence.text) <= MAX_SENTENCE and scene.sentence.text != "", "%s: the sentence is at most 25 words: %s" % [state, scene.sentence.text])
	expect(said.size() >= 7, "the states say different things (%d)" % said.size())


## With the page closed the play screen shows the sign, one sentence, and the words on its buttons.
func test_visible_words(scene: Node) -> void:
	var seen: Array[String] = []
	for state in STATES:
		scene.qa_mode(state)
		scene.pages.close()
		await _frames(2)
		var n := 0
		var labels: Array = []
		var worded: Array = []
		for node in scene.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or scene.page_layer.is_ancestor_of(c):
				continue
			if c is Label and (c as Label).text != "":
				labels.append(c)
				n += _words((c as Label).text)
			elif c is BaseButton and str(c.get("text")) != "":
				worded.append(c)
				n += _words(str(c.get("text")))
		seen.append("%s %d" % [state, n])
		expect(labels == [scene.sentence], "%s: the only words that are not on a button are the one sentence (%d labels)" % [state, labels.size()])
		var allowed: Array = [scene.sign_btn, scene.help_btn, scene.next_btn]
		expect(worded.all(func(b: Control) -> bool: return b in allowed), "%s: words stand only on the sign, on ? and on the main button" % state)
		for b in worded:
			expect(_words(str(b.get("text"))) <= 4, "%s: a button has at most four words: %s" % [state, str(b.get("text"))])
		expect(scene.sign_btn.text == Words.place(scene.index), "%s: the sign names the street and the number: %s" % [state, scene.sign_btn.text])
		expect(n <= MAX_VISIBLE, "%s: the play screen shows at most %d words with the page closed (%d)" % [state, MAX_VISIBLE, n])
	print("visible words: %s" % ", ".join(seen))
