extends SceneTree
## Hints on all 164 puzzles (16 Codewords levels, 48 grids, 100 sayings): the hint walk solves each
## in at most 26 steps, a wrong letter is named first, a hint never names a given, and the word
## it points at holds the number. Then the scene's two-tap hint: the first press shows, the second
## writes exactly the lit letter, and the explanation reaches the "?" sheet.

const R = preload("res://scripts/rules.gd")
const Presses = preload("res://scripts/presses.gd")
const Sayings = preload("res://scripts/sayings.gd")
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]
const MAX_STEPS := 26

var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: hints watchdog")
		quit(1))
	call_deferred("_run")


func _all_puzzles() -> Array:
	var out: Array = []
	out.append_array(R.LEVELS)
	out.append_array(Presses.LIST)
	out.append_array(Sayings.LIST)
	return out


func _in_slot(p: Dictionary, slot: int, n: int) -> bool:
	if slot < 0 or slot >= R.slots(p).size():
		return false
	for pos in R.slots(p)[slot]:
		if p["codes"][pos] == n:
			return true
	return false


## The letters a puzzle does not use, so a wrong letter can be placed without colliding.
func _unused_letters(p: Dictionary) -> Array:
	var out: Array = []
	for i in R.LETTERS.length():
		var c: String = R.LETTERS.substr(i, 1)
		if not (c in p["answer"]):
			out.append(c)
	return out


func _free_codes(p: Dictionary) -> Array:
	var out: Array = []
	for n in R.used_codes(p):
		if not (n in p["givens"]):
			out.append(n)
	return out


func _run() -> void:
	_clean()
	var puzzles := _all_puzzles()
	check(puzzles.size() == 164, "164 puzzles in all (got %d)" % puzzles.size())

	for k in puzzles.size():
		var p: Dictionary = puzzles[k]
		var tag := "puzzle %d" % k

		# The hint walk from blank.
		var walk: Array = R.blank(p)
		var steps := 0
		while not R.complete(p, walk) and steps <= MAX_STEPS:
			var h: Dictionary = R.hint(p, walk)
			if h.is_empty():
				break
			var n: int = h["code"]
			check(h["kind"] == "fill", "%s: a blank board only gets fill hints" % tag)
			check(not (n in p["givens"]), "%s: a hint never names a given" % tag)
			check(h["letter"] == p["answer"][n], "%s: the hint letter is the answer" % tag)
			check(_in_slot(p, h["slot"], n), "%s: the pointed word holds number %d" % [tag, n])
			walk = R.assign(p, walk, n, h["letter"])
			steps += 1
		check(R.complete(p, walk) and steps <= MAX_STEPS, "%s: the hint walk solves it in %d steps or fewer (took %d)" % [tag, MAX_STEPS, steps])

		# A wrong letter is named first: with two wrong letters, the lower number is named.
		var free := _free_codes(p)
		var unused := _unused_letters(p)
		if free.size() >= 2 and unused.size() >= 2:
			var lo: int = free[0]
			var hi: int = free[1]
			var board: Array = R.blank(p)
			board = R.assign(p, board, hi, unused[0])
			board = R.assign(p, board, lo, unused[1])
			var before: Array = board.duplicate()
			var h2: Dictionary = R.hint(p, board)
			check(h2.get("code", -1) == lo and h2.get("kind", "") == "fix", "%s: the lower wrong number is named first" % tag)
			check(h2.get("letter", "") == p["answer"][lo], "%s: the fix gives the right letter" % tag)
			check(_in_slot(p, h2.get("slot", -1), lo), "%s: the fix points at a word holding the number" % tag)
			check(board == before, "%s: hint does not change the board" % tag)
		elif free.size() >= 1 and unused.size() >= 1:
			var board1: Array = R.assign(p, R.blank(p), free[0], unused[0])
			var h1: Dictionary = R.hint(p, board1)
			check(h1.get("code", -1) == free[0] and h1.get("kind", "") == "fix", "%s: a single wrong letter is named" % tag)
			check(h1.get("letter", "") == p["answer"][free[0]], "%s: the single fix gives the right letter" % tag)

	# The scene: the first press shows, the second writes the lit letter.
	_clean()
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await process_frame
	scene.boards.erase("0")
	scene.level(0)
	var p0: Dictionary = R.LEVELS[0]
	var before_first: Array = scene.a.duplicate()
	scene.hint()
	check(scene.a == before_first, "scene: the first hint changes no letter")
	check(scene.lit_slot >= 0, "scene: the first hint lights a word")
	check(scene.why_text != "", "scene: the first hint sets the explanation")
	var lit_n: int = scene.selected
	check(lit_n > 0, "scene: the first hint selects a number")
	var why_first: String = scene.why_text
	scene.hint()
	check(scene.a[lit_n] == p0["answer"][lit_n], "scene: the second hint writes the lit letter")
	var changed := 0
	for i in 27:
		if scene.a[i] != before_first[i]:
			changed += 1
	check(changed == 1, "scene: the second hint writes exactly one letter (changed %d)" % changed)
	check(scene.why_text != why_first, "scene: the second hint explains the letter it wrote")

	# Changing the chosen number clears the lit word.
	scene.boards.erase("1")
	scene.level(1)
	scene.hint()
	check(scene.lit_slot >= 0, "scene: a hint lights a word before the choice changes")
	var other := 0
	for n in _free_codes(R.LEVELS[1]):
		if n != scene.selected and scene.a[n] == "":
			other = n
			break
	scene.choose(other)
	check(scene.lit_slot == -1, "scene: choosing another number clears the lit word")

	# Typing clears the lit word too.
	scene.hint()
	check(scene.lit_slot >= 0, "scene: the lit word is back after a hint")
	var typed := "Z" if scene.a[scene.selected] != "Z" else "Y"
	scene.put(typed)
	check(scene.lit_slot == -1, "scene: typing clears the lit word")

	# The explanation appears in the "?" sheet's WhyLabel.
	scene.boards.erase("2")
	scene.level(2)
	scene.hint()
	scene.sheets.open_help()
	await process_frame
	var why: Label = scene.sheet_layer.find_child("WhyLabel", true, false)
	check(why != null and why.text == scene.why_text, "scene: the help sheet's Why? shows the last hint's explanation")
	scene.sheets.close_sheets()

	scene.queue_free()
	await process_frame
	_clean()
	print("hints checks=%d failures=%d puzzles=%d" % [checks, failures, puzzles.size()])
	quit(0 if failures == 0 else 1)
