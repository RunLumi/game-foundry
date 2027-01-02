extends SceneTree
## The corner builder. A corner is fair when every run of two or more letters, across or down, is
## exactly one of its words, all words are joined and it fits the limits. Checked on thousands of
## random lists, with the checker written here from the cells, not with the builder's own rules.
## Prints checks=N failures=M; exits 1 on any failure.

const Grid = preload("res://scripts/grid.gd")
const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0
var reported := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message.left(40)):
			reported[message.left(40)] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("grid test watchdog")
		quit(1))
	call_deferred("_run")


## The runs a reader sees, from the letters alone.
func _runs(cells: Dictionary, w: int, h: int) -> Array:
	var out: Array = []
	for across in [true, false]:
		for line in (h if across else w):
			var text := ""
			var start := 0
			for i in (w if across else h) + 1:
				var c := Vector2i(i, line) if across else Vector2i(line, i)
				if cells.has(c):
					if text == "":
						start = i
					text += cells[c]
				else:
					if text.length() >= 2:
						out.append("%s:%d,%d:%s" % ["A" if across else "D", start if across else line, line if across else start, text])
					text = ""
	out.sort()
	return out


func _check(pool: Array, built: Dictionary, max_w: int, max_h: int) -> void:
	var cells := {}
	var own: Array = []
	var seen := {}
	for p in built["words"]:
		var word: String = p["word"]
		expect(pool.has(word), "only words from the list: %s" % word)
		expect(not seen.has(word), "a word once: %s" % word)
		seen[word] = true
		own.append("%s:%d,%d:%s" % ["A" if p["across"] else "D", p["x"], p["y"], word])
		for i in word.length():
			var c := Vector2i(p["x"], p["y"]) + (Vector2i(i, 0) if p["across"] else Vector2i(0, i))
			expect(not cells.has(c) or cells[c] == word[i], "crossing letters agree: %s" % word)
			cells[c] = word[i]
			expect(c.x >= 0 and c.y >= 0 and c.x < built["w"] and c.y < built["h"], "inside the corner: %s" % word)
	expect(built["w"] <= max_w and built["h"] <= max_h, "within %dx%d (%dx%d)" % [max_w, max_h, built["w"], built["h"]])
	own.sort()
	expect(_runs(cells, built["w"], built["h"]) == own, "no run but the words themselves: %s in %s" % [str(_runs(cells, built["w"], built["h"])), str(own)])
	# Joined: a walk from any cell reaches all.
	if not cells.is_empty():
		var reached := {}
		var todo: Array = [cells.keys()[0]]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if reached.has(c) or not cells.has(c):
				continue
			reached[c] = true
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(c + d)
		expect(reached.size() == cells.size(), "all words are joined")
	for a in built["words"]:
		for b in built["words"]:
			expect(a["word"] == b["word"] or not String(a["word"]).contains(b["word"]), "no word hides inside another: %s in %s" % [b["word"], a["word"]])


func _run() -> void:
	expect(Grid.build([], 6, 7, 7, 1)["words"].is_empty(), "an empty list builds nothing")
	var one := Grid.build(["ERNE"], 6, 7, 7, 1)
	expect(one["words"].size() == 1 and maxi(one["w"], one["h"]) == 4 and mini(one["w"], one["h"]) == 1, "one word is a line")
	var turned := Grid.build(["AMPHORA", "EMU"], 2, 5, 7, 3)
	expect(turned["words"].any(func(p: Dictionary) -> bool: return p["word"] == "AMPHORA" and not p["across"]) and turned["w"] <= 5, "a long word turns to fit")
	var list: Array = Words.first_meeting_order()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var total := 0
	var corners := 0
	var thin := 0
	var firsts := 0
	for round_ in 2500:
		var pool: Array = []
		var start := rng.randi_range(0, list.size() - 30)
		if round_ % 2 == 0:
			for i in 26:
				pool.append(list[start + i])
		else:
			while pool.size() < 26:
				var w: String = list[rng.randi_range(0, list.size() - 1)]
				if not pool.has(w):
					pool.append(w)
		var max_w := rng.randi_range(5, 7)
		var max_h := rng.randi_range(5, 7)
		var built := Grid.build(pool, 6, max_w, max_h, round_)
		_check(pool, built, max_w, max_h)
		corners += 1
		total += built["words"].size()
		if built["words"].size() < 4:
			thin += 1
		if pool[0].length() <= maxi(max_w, max_h):
			firsts += 1
			expect(built["words"].any(func(p: Dictionary) -> bool: return p["word"] == pool[0]), "the most urgent word is always in: %s" % pool[0])
	expect(float(total) / corners >= 5.3, "a corner holds about six words (%.2f)" % (float(total) / corners))
	expect(thin <= corners / 100, "hardly any thin corner (%d of %d)" % [thin, corners])
	var same := Grid.build(list.slice(0, 26), 6, 7, 7, 5)
	expect(Grid.build(list.slice(0, 26), 6, 7, 7, 5) == same, "the same list and seed give the same corner")
	# The builder's own reading of a grid matches the one here.
	expect(Grid.runs(same) == _runs(Grid.letters(same), same["w"], same["h"]), "Grid.runs reads the grid rightly")
	print("checks=%d failures=%d corners=%d mean_words=%.2f thin=%d firsts=%d" % [checks, failures, corners, float(total) / corners, thin, firsts])
	quit(1 if failures else 0)
