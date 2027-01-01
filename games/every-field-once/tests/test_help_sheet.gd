extends SceneTree
## The "?" page (scripts/guide_page.gd): the "?" button is named Help, is round and at least 44 pt; the page has
## how to lay the road and the four rules as drawn steps, a key row with its own drawing for every mark the
## map and the parish map can show, and "Why this stretch?", which gives the place and the reason of the last
## hint on this map; no paragraph is over 25 words; one tap on the close button closes it and gives focus back
## to the "?" button. With the page closed, the play screen shows only the name of the map, one sentence of at
## most 16 words and the words on its buttons: no rule paragraph. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const GuidePage = preload("res://scripts/guide_page.gd")
const GuideArt = preload("res://scripts/guide_art.gd")
const FieldMap = preload("res://scripts/field_map.gd")
const Display = preload("res://scripts/kit/display.gd")
const Clerk = preload("res://scripts/clerk.gd")
const I18n = preload("res://scripts/i18n.gd")

const STATES := ["first", "mid", "big", "last", "hint", "astray", "trouble", "done", "done1", "map1", "map2", "map179done"]
## Everything the map and the parish map can show, and every drawn button: each needs a row in the key.
const MARKS := ["post", "hedge", "gate", "lane", "number", "tick", "dashed", "gem", "band", "chosen", "fingerpost", "back", "bare", "place", "plot", "cart", "bar"]
const MAX_PARAGRAPH := 25
const MAX_SENTENCE := 16
## The name of the map ("Long Furlong · 30": 4), the sentence (16), "?" (1) and the main button (3).
const MAX_VISIBLE := 24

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
	await test_why(scene)
	test_sentences()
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
	var box := b.get_theme_stylebox("normal") as StyleBoxFlat
	expect(box != null and absf(b.size.x - b.size.y) < 1.0 and box.corner_radius_top_left >= int(b.size.y / 2.0) - 1, "it is round")
	expect(scene.frame.find_child("Strip", true, false).is_ancestor_of(b) and b.get_global_rect().end.x > scene.get_viewport_rect().size.x * 0.8, "it stands at the top right")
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
	expect(GuidePage.STEPS.size() == 5 and get_nodes_in_group("help_step").size() == 5, "the page has five steps: laying the road and the four rules (%d)" % get_nodes_in_group("help_step").size())
	expect(get_nodes_in_group("help_key").size() == GuidePage.KEY.size(), "the key has a row for every entry (%d)" % GuidePage.KEY.size())
	var keyed: Array = GuidePage.KEY.map(func(row: Array) -> String: return row[0])
	for mark in MARKS:
		expect(mark in keyed, "the key explains the mark \"%s\"" % mark)
	expect(keyed.size() == MARKS.size(), "and nothing else")
	# every mark field_map.gd can draw is one of them: its problems, the hint, the chosen square
	for kind in Clerk.TROUBLE:
		expect(kind in ["fork", "facing", "gates", "count", "under", "missed", "ring"], "the problem \"%s\" is drawn as a broken line, a broken ring or diamonds" % kind)
	# Steps and key are signs to press: the pressed one is marked, drawn large (a step) and put in words.
	for group in ["help_step", "help_key"]:
		var kinds: Array = GuidePage.STEPS if group == "help_step" else GuidePage.KEY
		var line := page.find_child("StepLine" if group == "help_step" else "KeyLine", true, false) as Label
		var rows: Array = get_nodes_in_group(group)
		expect(line != null and rows[0].get_meta("on"), "%s: the first one is pressed when the page opens" % group)
		var high := line.size.y
		for k in rows.size():
			var b := rows[k] as Button
			var words: String = GuidePage.line_of(kinds[k])
			expect(page.is_ancestor_of(b) and b.get_meta("kind") == kinds[k][0], "%s %d is %s" % [group, k, kinds[k][0]])
			expect(b.accessibility_name.ends_with(words), "%s %s says its sentence to a screen reader without being pressed" % [group, kinds[k][0]])
			expect(b.size.x >= 44.0 and b.size.y >= 44.0, "%s %s is at least 44 pt (%s)" % [group, kinds[k][0], str(b.size)])
			b.pressed.emit()
			await _frames(2)
			expect(line.text == words and words.length() > 8 and not words.contains("%"), "pressing %s says: %s" % [kinds[k][0], words])
			expect(line.get_visible_line_count() == line.get_line_count() and absf(line.size.y - high) < 1.0, "%s: whole, and nothing under it jumps (%.0f, was %.0f)" % [kinds[k][0], line.size.y, high])
			expect(rows.filter(func(o: Node) -> bool: return o.get_meta("on")) == [b], "only %s is marked" % kinds[k][0])
			var art: Node = page.find_child("Art_" + kinds[k][0], true, false)
			expect(art != null and (art.get_script() == GuideArt or art.get_script() == FieldMap) and not art.pal.is_empty(), "%s has its drawing" % kinds[k][0])
			expect(art.size.x >= (200.0 if group == "help_step" else 50.0) and art.size.y >= 50.0, "%s is drawn large enough (%s)" % [kinds[k][0], str(art.size)])
			if art.get_script() == FieldMap:
				expect(art.plain and art.buttons.is_empty() and art.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s is a piece of land that cannot be played" % kinds[k][0])
	expect(page.find_child("Stage", true, false).get_child_count() == 1, "one piece of land stands on the stage")
	_check_drawings()
	var why := page.find_child("WhyHeading", true, false) as Label
	expect(why != null and why.text == "Why this stretch?", "the page has the part \"Why this stretch?\"")
	var reasons: Array = get_nodes_in_group("help_why")
	expect(reasons.size() == GuidePage.WHY.size() and reasons.size() >= 2, "with how the hint reasons (%d)" % reasons.size())
	for i in reasons.size():
		expect(page.is_ancestor_of(reasons[i]) and (reasons[i] as Label).text == GuidePage.WHY[i], "reason %d is on the page" % i)
		expect((reasons[i] as Label).get_index() > why.get_index(), "reason %d stands under its heading" % i)
	expect(page.find_child("WhyNow", true, false) == null and page.find_child("WhyNone", true, false) != null, "with no hint asked for, the page says where its reason will stand")
	expect(_long_labels(page).is_empty(), "no paragraph is over 25 words: %s" % str(_long_labels(page)))
	for table in [GuidePage.STEPS.map(func(r: Array) -> String: return r[1]), GuidePage.KEY.map(func(r: Array) -> String: return r[1]), GuidePage.WHY, GuidePage.NOTES]:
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
	expect(scene.field_map.buttons[0].get_focus_mode_with_override() == Control.FOCUS_NONE, "and cannot wander to the map under the page")
	close.pressed.emit()
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.pages.open_name == "", "one tap closes the page")
	expect(scene.help_btn.has_focus(), "focus goes back to the ? button")
	expect(scene.field_map.buttons[0].get_focus_mode_with_override() == Control.FOCUS_ALL, "and the map can be reached again")
	expect(get_nodes_in_group("help_step").is_empty() or get_nodes_in_group("help_step").all(func(n: Node) -> bool: return n.is_queued_for_deletion()), "nothing of the page is left")
	scene.pages.open_help()
	await _frames(4)
	var below := _page(scene).find_child("CloseBelow", true, false) as Button
	expect(below != null and below.text == "Close", "there is a second Close at the foot of the page")
	below.pressed.emit()
	await _frames(3)
	expect(scene.page_layer.get_child_count() == 0 and scene.help_btn.has_focus(), "which closes it and gives focus back too")


## The pieces of land in the drawings are true to the rules they illustrate.
func _check_drawings() -> void:
	var land = Rules.read(GuidePage.LAND)
	expect(land != null and Rules.read(GuidePage.ONE) != null and Rules.read(GuidePage.TWO) != null, "the lands of the drawings are real boards")
	var road: Array = []
	for e in land.ne:
		road.append(land.answer[e] == Rules.ON)
	expect(land.is_done(road), "the road drawn for the rules keeps all four rules")
	var edge := PackedByteArray()
	edge.resize(land.ne)
	var used := PackedByteArray()
	used.resize(land.w * land.h)
	expect(land.think(edge, used, null, 0) == 1 and edge == land.answer, "and is the only road of that land")
	for kind in ["facing", "dashed", "gem", "tick", "band", "chosen", "once", "drag", "stone", "gate"]:
		var m = GuidePage.picture(kind, Palette_day(), ThemeDB.fallback_font)
		match kind:
			"facing":
				var deg: PackedInt32Array = m.board.degrees(m.road)
				var s: Array = m.trouble[0]["squares"]
				expect(m.trouble[0]["kind"] == "facing" and deg[s[0]] == 0 and deg[s[1]] == 0 and m.board.field[s[0]] != m.board.field[s[1]] and m.board.between(s[0], s[1]) >= 0, "the drawing of the hedge rule marks two empty squares across a hedge")
			"dashed":
				expect(m.trouble.size() == 1, "the broken line is drawn round a field")
			"gem":
				expect(m.trouble[0]["kind"] == "ring" and m.road.count(true) == 4, "the diamonds lie on a closed ring")
			"tick":
				expect(m.board.count_in(0, m.board.degrees(m.road)) == m.board.number[0], "the ticked milestone has its number")
			"stone":
				var deg2: PackedInt32Array = m.board.degrees(m.road)
				expect(m.board.count_in(0, deg2) == m.board.number[0] and m.board.count_in(1, deg2) != m.board.number[1], "the milestone step shows one reached and one not")
			"band":
				expect(m.pointing == 0, "the band is drawn round a stretch")
			"gate":
				var laid: Array = range(m.board.ne).filter(func(e: int) -> bool: return m.road[e])
				expect(laid.size() == 1 and m.board.field[m.board.ends[laid[0]].x] != m.board.field[m.board.ends[laid[0]].y], "the gate is drawn as a road crossing a hedge")
			"chosen":
				expect(m.selected == 0, "the ring is drawn round a square")
			"once":
				expect(m.outline_field == 0 and m.board.gates_in(0, m.road) == 2, "the field pointed out is entered once")
			"drag":
				expect(m.coach == 4 and m.road.count(true) == 0, "the first step shows the finger and no road yet")
		m.free()


func Palette_day() -> Dictionary:
	return load("res://scripts/palette.gd").DAY


## "Why this stretch?" gives the place and the reason of the last hint on this map, and nothing made up.
func test_why(scene: Node) -> void:
	scene.qa_mode("hint")
	expect(scene.pointing >= 0, "a hint is showing")
	var said: String = scene.status.text
	scene.help_btn.pressed.emit()
	await _frames(4)
	var now := _page(scene).find_child("WhyNow", true, false) as Label
	var b = scene.board
	var e: int = scene.pointing
	var place := "Between row %d, column %d and row %d, column %d." % [b.ends[e].x / b.w + 1, b.ends[e].x % b.w + 1, b.ends[e].y / b.w + 1, b.ends[e].y % b.w + 1]
	expect(now != null and now.text == place + " " + said and said == Clerk.reason(scene.hint), "while a hint shows, the page gives its place and its sentence: %s" % (now.text if now != null else ""))
	expect(now != null and now.get_index() == _page(scene).find_child("WhyHeading", true, false).get_index() + 1, "directly under \"Why this stretch?\"")
	expect(_page(scene).find_child("WhyNone", true, false) == null, "and not the line for when there is none")
	scene.page_layer.find_child("CloseButton", true, false).pressed.emit()
	await _frames(3)
	expect(scene.pointing == e and scene.status.text == said, "closing the page leaves the hint standing")
	# after the hint has laid its stretch, the reason can still be read
	scene.on_hint()
	expect(scene.pointing == -1 and scene.road[e], "the hint lays its stretch")
	scene.pages.open_help()
	await _frames(3)
	now = _page(scene).find_child("WhyNow", true, false) as Label
	expect(now != null and now.text == place + " " + said, "and the page still says why it was laid")
	scene.pages.close()
	scene.qa_mode("astray")
	scene.pages.open_help()
	await _frames(3)
	now = _page(scene).find_child("WhyNow", true, false) as Label
	expect(now != null and now.text.ends_with(Clerk.WRONG), "for a stretch that is not part of the road it says so: %s" % (now.text if now != null else ""))
	scene.pages.close()
	for state in ["mid", "done", "first"]:
		scene.qa_mode(state)
		scene.pages.open_help()
		await _frames(3)
		expect(_page(scene).find_child("WhyNow", true, false) == null and _page(scene).find_child("WhyNone", true, false) != null, "%s: no hint on this map, nothing repeated" % state)
		scene.pages.close()


## Every sentence clerk.gd can say, at its longest.
func test_sentences() -> void:
	# The three reasons that lay a stretch say what the reasoning knows, not what the player must already see.
	expect(Clerk.REASONS[Rules.R_CELL] == "This square must be on the road, and only two ways are left for it.", "R_CELL: must be on the road")
	expect(Clerk.REASONS[Rules.R_GATES] == "This field needs a way in and a way out, and only two gates are left.", "R_GATES: says what a field needs")
	expect(Clerk.REASONS[Rules.R_INNER_ALL] == "The squares of road in this field can only be joined by these stretches.", "R_INNER_ALL: the stretches that can join them")
	expect(GuidePage.KEY.any(func(r: Array) -> bool: return r[1] == "A gate is a place where the road can cross a hedge."), "the key says what a gate is")
	_check_r_cell_premise()
	var all: Array = [Clerk.COACH_DRAG, Clerk.COACH_RING, Clerk.COACH_STONE, Clerk.PROGRESS % [18, 18], Clerk.HOME, Clerk.HOME_HELPED, Clerk.WRONG, Clerk.RUNS, Clerk.CHOSEN]
	all.append_array(Clerk.REASONS.values())
	all.append_array(Clerk.TROUBLE.values())
	for line in all:
		expect(_words(line) <= MAX_SENTENCE, "at most %d words (%d): %s" % [MAX_SENTENCE, _words(line), line])
		expect(String(line).ends_with("."), "a whole sentence: %s" % line)
	expect(Clerk.REASONS.size() == 15 and Clerk.TROUBLE.size() == 7, "a sentence for each of the 15 reasons and the 7 problems")
	for kind in [Rules.P_FORK, Rules.P_GATES, Rules.P_COUNT, Rules.P_RING]:
		expect(Clerk.TROUBLE.has(kind), "every problem rules.gd names has its sentence: %s" % kind)


## R_CELL is given for squares that have no stretch yet: the sentence must not say the square "is on the road".
## Counted over the hints of 24 maps from the empty board.
func _check_r_cell_premise() -> void:
	var uses := 0
	var bare := 0
	for i in range(0, 180, 8):
		var b = load("res://scripts/parish.gd").board(i)
		var road: Array = []
		road.resize(b.ne)
		road.fill(false)
		for _k in b.ne:
			var h: Dictionary = b.hint(road)
			if h.is_empty():
				break
			if int(h["why"]) == Rules.R_CELL:
				uses += 1
				if b.degrees(road)[int(h["subject"])] == 0:
					bare += 1
			road[int(h["edge"])] = true
	expect(uses > 100 and bare > 0, "R_CELL is used for squares with no stretch yet (%d of %d uses)" % [bare, uses])
	var said: String = Clerk.REASONS[Rules.R_CELL]
	expect(not said.contains(" is on the road") and not said.contains(" has only") and said.contains("must be"), "so its sentence claims only what the reasoning concluded: %s" % said)
	for why in [Rules.R_CELL, Rules.R_GATES, Rules.R_INNER_ALL, Rules.R_TRY_ON]:
		expect(not String(Clerk.REASONS[why]).contains(" is on the road"), "reason %d does not say a square is on the road" % why)
	print("R_CELL: %d uses on 24 maps, %d for a square with no stretch yet" % [uses, bare])


## The text budget: with the page closed, the play screen shows the name of the map, one sentence, "?" and the
## words on its buttons. No rule paragraph, no legend.
func test_visible_words(scene: Node) -> void:
	for state in STATES:
		scene.qa_mode(state)
		await _frames(3)
		var total := 0
		var shown: Array[String] = []
		for node in scene.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or not (c is Label or c is Button):
				continue
			var text := str(c.get("text"))
			if text == "":
				continue
			shown.append(text)
			total += _words(text)
		var labels: Array = scene.frame.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree())
		expect(labels.size() == 1 and labels[0] == scene.status, "%s: the only label on the play screen is the status line" % state)
		expect(_words(scene.status.text) <= MAX_SENTENCE and scene.status.text != "", "%s: the status line is one short sentence (%d words): %s" % [state, _words(scene.status.text), scene.status.text])
		expect(total <= MAX_VISIBLE, "%s: the play screen shows %d words, at most %d: %s" % [state, total, MAX_VISIBLE, str(shown)])
		expect(shown.size() <= 4, "%s: text stands in at most four places (%d): %s" % [state, shown.size(), str(shown)])
		for b in [scene.undo_btn, scene.hint_btn, scene.again_btn]:
			expect(b.text == "" and b.accessibility_name != "", "%s: %s is a drawn sign with a spoken name" % [state, b.accessibility_name])
	print("words on the play screen: first map %d, mid-game %d, finished %d" % [_count(scene, "first"), _count(scene, "mid"), _count(scene, "done")])


func _count(scene: Node, state: String) -> int:
	scene.qa_mode(state)
	var total := 0
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if c.is_visible_in_tree() and (c is Label or c is Button) and str(c.get("text")) != "":
			total += _words(str(c.get("text")))
	return total
