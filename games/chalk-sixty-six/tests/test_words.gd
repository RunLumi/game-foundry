extends "res://tests/harness.gd"
## The text budget of the play screen (AGENTS.md, play-first screens): with the help sheet and
## the slate closed, the only words on the table are the two names, the numbers on the slate's
## edge, one note that changes with play, and the labels of the action chips. No rule paragraph,
## no legend. Counted at the first hand (with the coach), in the middle of a hand, with a
## marriage on offer, with the talon closed, and while a question is asked.
const Words = preload("res://scripts/words.gd")
const MAX_NOTE_WORDS := 14
const MAX_WORDS := 24


func _words(text: String) -> int:
	var n := 0
	for w in text.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


func run() -> void:
	label = "text budget"
	fresh()
	var main: Node = await launch()
	var report: Array[String] = []
	for state in ["coach", "mid", "marriage", "closed", "ask"]:
		if state == "ask":
			main.qa_mode("first")
			main.table._ask("close")
		else:
			main.qa_mode(state)
		await settle()
		var t: Control = main.table
		expect(not main.slate.visible and not main.rule_card.visible, "%s: the table alone is showing" % state)
		var total := 0
		var texts: Array[String] = []
		for node in shown(t):
			var c := node as Control
			if not (c is Label or c is BaseButton):
				continue
			var text := str(c.get("text")).strip_edges()
			if text == "":
				continue
			texts.append(text)
			total += _words(text)
			if c != t.status:
				expect(_words(text) <= 3, "%s: everything but the note is a name, a number or a short label: \"%s\"" % [state, text])
		var note_words := _words(t.status.text)
		expect(note_words <= MAX_NOTE_WORDS, "%s: the note is one short line (%d words): %s" % [state, note_words, t.status.text])
		expect(total <= MAX_WORDS, "%s: at most %d words on the play screen (%d): %s" % [state, MAX_WORDS, total, " | ".join(texts)])
		expect(t.find_children("*", "RichTextLabel", true, false).is_empty(), "%s: no block of text on the table" % state)
		report.append("%s %d" % [state, total])
	# Every line the note can show is within the budget too.
	var lines: Array = [Words.PROMPT_LEAD, Words.PROMPT_FOLLOW, Words.MUST_BEAT, Words.MUST_FOLLOW, Words.MUST_TRUMP, Words.HINT_SHOWN, Words.MARRIAGE_READY,
		Words.ASK_CLOSE, Words.ASK_CLAIM, Words.TALON_EMPTY]
	lines.append_array(Words.COACH)
	for line: String in lines:
		expect(_words(line) <= MAX_NOTE_WORDS, "the line is within %d words: %s" % [MAX_NOTE_WORDS, line])
	for key: String in Words.EVENT:
		expect(_words(Words.EVENT[key]) + 2 <= MAX_NOTE_WORDS, "the event line with the prompt after it is within budget: %s" % Words.EVENT[key])
	expect(Words.COACH.size() == 3, "the coach has three lines")
	print("WORDS on the play screen: " + ", ".join(report))
	await quit_scene(main)
	fresh()
