extends SceneTree
## The 148 printed puzzles (48 Codewords grids, 100 Cryptogram sayings), checked from their data
## alone: rules.gd is not called. Each puzzle's layout, answers, givens, word lists and the
## difficulty ramp of the sayings.

const Presses = preload("res://scripts/presses.gd")
const Sayings = preload("res://scripts/sayings.gd")

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const WORDS_FILE := "res://tools/words_fill.txt"
const SAYINGS_FILE := "res://tools/sayings.txt"
const RAMP := 20

var checks := 0
var failures := 0
var grid_words: Dictionary = {}
var sayings_lines: Dictionary = {}
var word_tokens: Dictionary = {}
var seen_sayings: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: puzzle watchdog")
		quit(1))
	_run()


## The lines of a text file under res://, read with FileAccess from its real path.
func _lines(res_path: String) -> PackedStringArray:
	var f := FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.READ)
	if f == null:
		return PackedStringArray()
	return f.get_as_text().split("\n")


func _run() -> void:
	var word_lines := _lines(WORDS_FILE)
	var saying_lines := _lines(SAYINGS_FILE)
	expect(word_lines.size() > 0, "word list is readable: %s" % WORDS_FILE)
	expect(saying_lines.size() > 0, "sayings list is readable: %s" % SAYINGS_FILE)
	for line in word_lines:
		for w in line.strip_edges().split(" ", false):
			grid_words[w.strip_edges().to_upper()] = true  # the list is lower case
	for line in saying_lines:
		var text := line.strip_edges()
		if text == "":
			continue
		sayings_lines[text] = true
		for w in text.split(" ", false):
			word_tokens[w] = true

	expect(Presses.LIST.size() == 48, "48 Codewords grids (got %d)" % Presses.LIST.size())
	expect(Sayings.LIST.size() == 100, "100 Cryptogram sayings (got %d)" % Sayings.LIST.size())
	for i in Presses.LIST.size():
		_check_puzzle("grid %d" % i, Presses.LIST[i], true)
	for i in Sayings.LIST.size():
		_check_puzzle("saying %d" % i, Sayings.LIST[i], false)
	_check_ramp(Sayings.LIST)

	print("puzzle checks=%d failures=%d puzzles=%d" % [checks, failures, Presses.LIST.size() + Sayings.LIST.size()])
	quit(0 if failures == 0 else 1)


func _neighbours(q: int, w: int, rows: int) -> Array:
	var out: Array = []
	var r := q / w
	var c := q % w
	if r > 0:
		out.append(q - w)
	if r < rows - 1:
		out.append(q + w)
	if c > 0:
		out.append(q - 1)
	if c < w - 1:
		out.append(q + 1)
	return out


func _check_puzzle(tag: String, p: Dictionary, grid: bool) -> void:
	var codes: Array = p["codes"]
	var answer: Array = p["answer"]
	var givens: Array = p["givens"]
	var slots: Array = p["slots"]
	var w: int = p["w"]
	var rows: int = codes.size() / w
	expect(codes.size() % w == 0, "%s: squares are a multiple of the width %d" % [tag, w])
	var coded := true
	for c in codes:
		coded = coded and typeof(c) == TYPE_INT and c >= 0 and c <= 26
	expect(coded, "%s: every code is 0..26" % tag)
	expect(answer.size() == 27 and answer[0] == "", "%s: answer has 27 entries and none for 0" % tag)
	if answer.size() != 27 or not coded:
		return

	var used := {}
	for c in codes:
		if c > 0:
			used[c] = true
	var letters_seen := {}
	var letters_ok := true
	for n in range(1, 27):
		var a: String = answer[n]
		if used.has(n):
			letters_ok = letters_ok and a.length() == 1 and LETTERS.contains(a) and not letters_seen.has(a)
			letters_seen[a] = true
		else:
			letters_ok = letters_ok and a == ""
	expect(letters_ok, "%s: each used number has one capital letter, no letter twice, unused numbers none" % tag)

	var given_set := {}
	var givens_ok := givens.size() >= 2 and givens.size() <= 8
	for n in givens:
		givens_ok = givens_ok and used.has(n) and not given_set.has(n)
		given_set[n] = true
	expect(givens_ok, "%s: 2 to 8 givens, each a used number, no repeats (%s)" % [tag, str(givens)])

	var covered := {}
	var words: Array = []
	var distinct := {}
	for slot in slots:
		var min_len := 3 if grid else 1
		var first: int = slot[0]
		var last: int = slot[slot.size() - 1]
		var across := true
		for i in slot.size():
			if slot[i] != first + i:
				across = false
		var down := false
		if not across and grid:
			down = true
			for i in slot.size():
				if slot[i] != first + i * w:
					down = false
		var straight := across or down
		if across:
			straight = straight and (first / w) == (last / w)
		if not grid:
			straight = straight and across
		var in_range := first >= 0 and last < codes.size()
		var word := ""
		var full := true
		if in_range:
			for pos in slot:
				full = full and codes[pos] > 0
				word += answer[codes[pos]]
		var bounded := false
		if in_range and straight:
			if across:
				var c0 := first % w
				var c1 := last % w
				bounded = (c0 == 0 or codes[first - 1] == 0) and (c1 == w - 1 or codes[last + 1] == 0)
			else:
				var r0 := first / w
				var r1 := last / w
				bounded = (r0 == 0 or codes[first - w] == 0) and (r1 == rows - 1 or codes[last + w] == 0)
		expect(slot.size() >= min_len and straight and in_range and full and bounded,
			"%s: slot %s is a straight unbroken run of filled squares bounded by empty squares or the edge" % [tag, str(slot)])
		if not in_range:
			continue
		for pos in slot:
			covered[pos] = true
		words.append(word)
		if grid:  # sayings may repeat a short word such as THE; grids may not
			expect(not distinct.has(word), "%s: the word %s occurs once in the grid" % [tag, word])
		distinct[word] = true
		if grid:
			expect(grid_words.has(word), "%s: %s is in tools/words_fill.txt" % [tag, word])

	for pos in codes.size():
		if codes[pos] > 0:
			expect(covered.has(pos), "%s: filled square %d is in a slot" % [tag, pos])

	if grid:
		expect((w == 7 or w == 8) and rows == w, "%s: a 7x7 or 8x8 grid (%dx%d)" % [tag, w, rows])
		var filled: Array = []
		for pos in codes.size():
			if codes[pos] > 0:
				filled.append(pos)
		if not filled.is_empty():
			var reached := {filled[0]: true}
			var queue: Array = [filled[0]]
			while not queue.is_empty():
				var q: int = queue.pop_back()
				for nb in _neighbours(q, w, rows):
					if codes[nb] > 0 and not reached.has(nb):
						reached[nb] = true
						queue.append(nb)
			expect(reached.size() == filled.size(), "%s: the grid is connected" % tag)
	else:
		expect(rows <= 7, "%s: at most 7 rows (%d)" % [tag, rows])
		var text := " ".join(words)
		expect(sayings_lines.has(text), "%s: the saying is a line of tools/sayings.txt (%s)" % [tag, text])
		for word in words:
			expect(word_tokens.has(word), "%s: %s is a word of tools/sayings.txt" % [tag, word])
		expect(not seen_sayings.has(text), "%s: no other saying is the same" % tag)
		seen_sayings[text] = true


## Sayings never ask for more than two givens more than the one before, and the last twenty
## carry fewer givens on average than the first twenty.
func _check_ramp(list: Array) -> void:
	for i in range(1, list.size()):
		var rise: int = list[i]["givens"].size() - list[i - 1]["givens"].size()
		expect(rise <= 2, "saying %d has at most two more givens than saying %d (rise %d)" % [i, i - 1, rise])
	var first := 0.0
	var last := 0.0
	for i in RAMP:
		first += list[i]["givens"].size()
		last += list[list.size() - RAMP + i]["givens"].size()
	expect(last / RAMP < first / RAMP, "the last %d sayings average fewer givens than the first %d (%.2f vs %.2f)" % [RAMP, RAMP, last / RAMP, first / RAMP])
