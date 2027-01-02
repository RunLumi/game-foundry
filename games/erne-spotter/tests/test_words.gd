extends SceneTree
## The word list: enough words, each once, letters A to Z only and short enough for the grid, each
## with a habitat, a tier, a short clue that does not give the answer away, and a note that fits.
## Prints checks=N failures=M; exits 1 on any failure.

const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var letters := RegEx.create_from_string("^[A-Z]{2,7}$")
	var seen := {}
	var per_habitat := {}
	var per_tier := {1: 0, 2: 0, 3: 0}
	expect(Words.count() >= 370, "at least 370 words (%d)" % Words.count())
	expect(Words.habitats().size() == Words.HABITATS.size(), "every habitat in the data has a name")
	for e in Words.all():
		var w: String = e["word"]
		var clue: String = e["clue"]
		expect(letters.search(w) != null, "%s: 2 to 7 letters A to Z" % w)
		expect(not seen.has(w), "%s: listed once" % w)
		seen[w] = true
		expect(Words.HABITATS.has(e["habitat"]), "%s: a known habitat (%s)" % [w, e["habitat"]])
		per_habitat[e["habitat"]] = int(per_habitat.get(e["habitat"], 0)) + 1
		expect(e["tier"] in [1, 2, 3], "%s: tier 1, 2 or 3" % w)
		per_tier[e["tier"]] += 1
		expect(clue.length() >= 3 and clue.length() <= 46, "%s: the clue fits two lines (%d)" % [w, clue.length()])
		expect(not clue.ends_with("."), "%s: a clue has no full stop" % w)
		expect(String(e["note"]).length() <= 62, "%s: the note is short (%d)" % [w, String(e["note"]).length()])
		var said := RegEx.create_from_string("(?i)\\b%s(s|es)?\\b" % w)
		expect(said.search(clue) == null, "%s: the clue does not say the word" % w)
		if w.length() >= 4:
			expect(not clue.to_upper().contains(w), "%s: the clue does not hide the word" % w)
	var clues := {}
	for e in Words.all():
		expect(not clues.has(e["clue"]), "two words share a clue: %s and %s" % [e["word"], clues.get(e["clue"], "")])
		clues[e["clue"]] = e["word"]
	for key in Words.HABITATS:
		expect(int(per_habitat.get(key, 0)) >= 25, "habitat %s holds at least 25 words" % key)
		expect(Words.in_habitat(key).size() == int(per_habitat.get(key, 0)), "habitat %s lists its words" % key)
	expect(per_tier[1] >= 80, "enough common words to start on (%d)" % per_tier[1])
	var order := Words.first_meeting_order()
	expect(order.size() == Words.count(), "every word is offered once")
	var last := 1
	var unique := {}
	for w in order:
		var tier: int = Words.entry(w)["tier"]
		expect(tier >= last, "the most met words come first")
		last = tier
		unique[w] = true
	expect(unique.size() == order.size(), "no word is offered twice")
	expect(Words.first_meeting_order() == order, "every phone starts the same way")
	expect(order[0] == "ERNE", "the first word is the one the game is named for")
	print("checks=%d failures=%d words=%d" % [checks, failures, Words.count()])
	quit(1 if failures else 0)
