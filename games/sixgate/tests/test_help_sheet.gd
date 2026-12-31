extends SceneTree
## The "?" button, the key for every board mark, "Why?", the dice record and focus return;
## and the text budget of the play screen with sheets closed.
const R = preload("res://scripts/rules.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const KEY_TEXTS := ["Ring, bar, dot, diamond", "Star: a safe", "Marked square", "Halo", "Line and ring", "Cross", "Star badge", "House", "Gate badge", "Two bars", "Arrow head", "Number", "Dashed arrow", "Dashed ring", "Pips", "Coloured tiles", "Middle square", "Heavy border", "Ring round the die", "Small dice"]
## Every badge the board can draw (rules.gd preview kinds) and the key line that explains it.
const BADGE_KEYS := {"capture": "Cross", "safe": "Star badge", "home": "House", "enter": "Gate badge", "block": "Two bars", "move": "Arrow head"}
## The four marks the key must draw, by the kind of drawn example each one uses (help_art.gd).
const NEW_KINDS := {"tiles": "Coloured tiles", "middle": "Middle square", "border": "Heavy border", "ring": "Ring round the die", "rolls": "Small dice"}
const STATUS_MAX := 10
const NAMES := ["Sixgate", "Ludo", "You", "Aloe", "Bay", "Cress", "Dill", "Ring", "Bar", "Dot", "Diamond"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("help sheet watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## With sheets closed the play screen shows the name, the sides' names, one status line and
## button words. Nothing else: no rule text, no legend.
func _budget(s: Node, where: String) -> int:
	var extra: Array = []
	var words := 0
	for node in s.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or l.text == "":
			continue
		words += l.text.split(" ", false).size()
		if l == s.status:
			continue
		if not l.text in NAMES:
			extra.append(l.text)
	expect(extra.is_empty(), "%s: no instruction text on the play screen: %s" % [where, extra])
	var status_words: int = s.status.text.split(" ", false).size()
	expect(status_words <= STATUS_MAX, "%s: status within %d words (%d: %s)" % [where, STATUS_MAX, status_words, s.status.text])
	for node in s.find_children("*", "Button", true, false):
		var b := node as Button
		if b.is_visible_in_tree() and b.text != "":
			words += b.text.split(" ", false).size()
			expect(b.text.split(" ", false).size() <= 2, "%s: a button is a word or two: %s" % [where, b.text])
	return words


func _run() -> void:
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(5)
	var first := _budget(s, "first board")
	print("words on the first play screen: %d" % first)
	expect(first <= 20, "the first screen shows at most 20 words (%d)" % first)
	var help: Button = s.help_btn
	expect(help.size.x >= 44 and help.size.y >= 44 and help.text == "?" and help.accessibility_name == "Help", "a ? button of at least 44 pt named Help")
	expect(help.get_parent() == s.title_label.get_parent().get_parent(), "it sits in the header")
	help.pressed.emit()
	await _settle()
	var sheet: Control = s.sheets.help_sheet()
	expect(sheet != null and sheet.is_visible_in_tree(), "Help opens the sheet")
	var names: Array = get_nodes_in_group("help_key").filter(func(k: Node) -> bool: return sheet.is_ancestor_of(k)).map(func(k: Node) -> String: return k.accessibility_name)
	for want in KEY_TEXTS:
		expect(names.any(func(t: String) -> bool: return t.contains(want)), "the key explains: %s" % want)
	for kind in BADGE_KEYS:
		expect(names.any(func(t: String) -> bool: return t.begins_with(BADGE_KEYS[kind])), "the badge for %s is in the key" % kind)
	expect((sheet.find_child("WhyLabel", true, false) as Label).text == "No hint used yet.", "Why? starts empty")
	var pictures := 0
	for k in get_nodes_in_group("help_key"):
		pictures += 1 if sheet.is_ancestor_of(k) and k.get_child(0) is Control and not k.get_child(0) is Label else 0
	expect(pictures == KEY_TEXTS.size(), "every key line has its drawn mark (%d)" % pictures)
	var kinds: Array = []
	for k in get_nodes_in_group("help_key"):
		if sheet.is_ancestor_of(k) and k.get_child_count() > 0 and k.get_child(0) is HelpArt:
			kinds.append(k.get_child(0).kind)
	for kind in NEW_KINDS:
		expect(kinds.has(kind), "the key draws the %s mark (%s)" % [NEW_KINDS[kind], kind])
	var steps := 0
	for l in sheet.find_children("*", "Label", true, false):
		steps += 1 if (l as Label).text.left(3) in ["1. ", "2. ", "3. "] else 0
	expect(steps == 3, "the rules are three illustrated steps (%d)" % steps)
	expect(sheet.find_child("DiceRecord", true, false) != null, "the dice record is on the sheet")
	var words := 0
	for l in sheet.find_children("*", "Label", true, false):
		words += (l as Label).text.split(" ", false).size()
	print("words on the help sheet: %d" % words)
	expect(words <= 260, "the help sheet stays short (%d words)" % words)
	(sheet.find_child("CloseButton", true, false) as Button).pressed.emit()
	await _settle()
	expect(s.sheets.help_sheet() == null and root.gui_get_focus_owner() == help, "Close returns focus to Help")
	# The settings, with a switch for each kind of nudge when the build can send them, are
	# two taps from the play screen: Menu, then the switch.
	s.menu_btn.pressed.emit()
	await _settle()
	expect(s.sheet_layer.find_child("ReduceMotionToggle", true, false) != null and s.sheet_layer.find_child("AutoToggle", true, false) != null, "Menu holds the switches")
	s.sheets.close_and_return()
	s.qa_mode("choose")
	s.hint()
	help.pressed.emit()
	await _settle()
	expect((s.sheets.help_sheet().find_child("WhyLabel", true, false) as Label).text == s.why_text and s.why_text != "", "Why? explains the last hint")
	expect((s.sheets.help_sheet().get_child(0) as Label).text == "Why?", "and comes first once a hint was used")
	s.sheets.close_and_return()
	for mode in ["launch", "roll", "choose", "capture", "captured", "six", "hint", "two", "blocks", "win", "lose"]:
		s.qa_mode(mode)
		await _settle(2)
		s.sheets.close_sheets()
		s.render()
		_budget(s, mode)
	# The blocks line in the help follows the switch.
	s.qa_mode("blocks")
	s.sheets.open_help()
	await _settle(2)
	var texts: Array = s.sheets.help_sheet().find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	expect(texts.any(func(t: String) -> bool: return t.begins_with("Blocks are on")), "with blocks on, the help says so")
	s.sheets.close_and_return()
	s.qa_mode("roll")
	s.sheets.open_help()
	await _settle(2)
	texts = s.sheets.help_sheet().find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	expect(texts.any(func(t: String) -> bool: return t.begins_with("Blocks are off")), "with blocks off, the help says what happens instead")
	s.sheets.close_and_return()
	s.queue_free()
	await _settle(1)
	print("help sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
