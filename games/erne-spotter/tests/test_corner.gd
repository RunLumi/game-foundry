extends SceneTree
## Filling a corner: typing, moving, erasing, a wrong word, a peek, how each word is judged, and
## keeping a half-filled corner. A fixed corner: ERNE across, EMU down from its first E, NAAN down
## from its N. Prints checks=N failures=M; exits 1 on any failure.

const Corner = preload("res://scripts/corner.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _new():
	var c := Corner.new()
	c.setup({"w": 4, "h": 4, "words": [
		{"word": "ERNE", "x": 0, "y": 0, "across": true},
		{"word": "EMU", "x": 0, "y": 0, "across": false},
		{"word": "NAAN", "x": 2, "y": 0, "across": false}]})
	return c


func _type(c, text: String) -> Dictionary:
	var out := {}
	for ch in text:
		out = c.type_letter(ch)
	return out


func _initialize() -> void:
	var c = _new()
	expect(c.cells.size() == 9 and c.active == 0 and c.cursor == Vector2i(0, 0), "nine squares, the first word in hand")
	c.type_letter("e")
	expect(c.cells[Vector2i(0, 0)]["typed"] == "E" and c.cursor == Vector2i(1, 0), "a letter goes in and the cursor moves on")
	var out := _type(c, "RNE")
	expect(out["found"] == [0] and c.words[0]["found"] and not out["wrong"], "ERNE is found")
	expect(c.cells[Vector2i(3, 0)]["locked"] and c.outcome(0) == Spotter.CLEAN, "locked and judged clean")
	expect(c.type_letter("X")["cell"] == null, "a found word takes no more letters")
	expect(not c.erase(), "nor gives any up")

	c.step_word(1)
	expect(c.active == 1 and c.cursor == Vector2i(0, 1), "the next word starts at its first empty square")
	out = _type(c, "MA")
	expect(out["wrong"] and c.shows_wrong() and not c.words[1]["found"], "EMA is not right")
	expect(c.outcome(1) == Spotter.MISSED, "a wrong word comes back soon")
	c.erase()
	expect(c.cells[Vector2i(0, 2)]["typed"] == "" and c.cursor == Vector2i(0, 2), "erase clears the square at the cursor")
	c.erase()
	expect(c.cells[Vector2i(0, 1)]["typed"] == "" and c.cursor == Vector2i(0, 1), "then steps back")
	expect(not c.erase(), "never into a locked square")
	out = _type(c, "MU")
	expect(out["found"] == [1], "EMU is found after all")
	expect(c.outcome(1) == Spotter.MISSED, "and stays due, having been wrong once")

	c.step_word(1)
	expect(c.active == 2 and c.cursor == Vector2i(2, 1), "NAAN's first letter came from ERNE")
	var peeked := c.peek()
	expect(peeked["cell"] == Vector2i(2, 1) and c.cells[Vector2i(2, 1)]["typed"] == "A" and c.cells[Vector2i(2, 1)]["locked"], "a peek shows one letter")
	expect(c.words[2]["peeked"] and c.cells[Vector2i(2, 1)]["peeked"], "and marks it")
	out = _type(c, "AN")
	expect(out["found"] == [2] and c.done(), "the corner is full")
	expect(c.outcome(2) == Spotter.MISSED, "a peeked word comes back soon")

	# Crossings that do most of the work count neither way.
	var d := Corner.new()
	d.setup({"w": 3, "h": 2, "words": [
		{"word": "ADO", "x": 0, "y": 0, "across": true},
		{"word": "AD", "x": 0, "y": 0, "across": false},
		{"word": "DO", "x": 1, "y": 0, "across": false}]})
	d.select_word(1)
	_type(d, "AD")
	d.select_word(2)
	_type(d, "DO")
	expect(d.words[0]["found"] == false, "ADO still lacks a letter")
	d.select_word(0)
	_type(d, "O")
	expect(d.done(), "done")
	expect(d.outcome(0) == Spotter.PASSED, "one letter of three is not a test of the word")
	expect(d.outcome(1) == Spotter.CLEAN and d.outcome(2) == Spotter.CLEAN, "typed in full while in hand")

	# The word in hand is the one judged.
	var e = _new()
	e.select_word(2)
	_type(e, "NAAN")
	e.select_word(0)
	e.cursor = Vector2i(0, 0)
	_type(e, "XR")
	expect(not e.words[0]["wrong"] and not e.shows_wrong(), "not full yet")
	var blamed = e.type_letter("E")
	expect(blamed["wrong"] and e.words[0]["wrong"] and not e.words[1]["wrong"], "the full word in hand is marked")
	# A crossing word filled wrongly by accident is not blamed.
	var k = _new()
	k.cells[Vector2i(0, 1)]["typed"] = "M"
	k.cells[Vector2i(0, 2)]["typed"] = "U"
	var quiet = k.type_letter("X")
	expect(not quiet["wrong"] and not k.words[1]["wrong"] and not k.words[0]["wrong"], "EMU read XMU by accident")

	# Taps.
	var f = _new()
	f.select_cell(Vector2i(0, 2))
	expect(f.active == 1 and f.cursor == Vector2i(0, 2), "a square picks its word")
	f.select_cell(Vector2i(0, 0))
	expect(f.active == 1, "a crossing keeps the word in hand")
	f.select_cell(Vector2i(0, 0))
	expect(f.active == 0, "a second tap turns the corner")
	f.select_cell(Vector2i(9, 9))
	expect(f.active == 0, "a square outside does nothing")
	f.step_word(-1)
	expect(f.active == 2, "previous goes round")

	# Keeping a half-filled corner.
	var g = _new()
	_type(g, "ER")
	g.select_word(1)
	g.peek()
	var saved: Variant = JSON.parse_string(JSON.stringify(g.to_dict()))
	var h := Corner.new()
	expect(h.from_dict(saved, Words.has), "the corner is read back")
	expect(h.cells[Vector2i(1, 0)]["typed"] == "R" and h.cells[Vector2i(0, 1)]["typed"] == "M" and h.cells[Vector2i(0, 1)]["locked"], "letters and locks kept")
	expect(h.active == g.active and h.cursor == g.cursor and h.words[1]["peeked"], "and the word in hand")
	expect(h.to_dict() == g.to_dict(), "nothing changes on the way")
	for broken in [null, {}, {"words": []}, {"words": [7]}, {"words": [{"word": "ZZZZ", "x": 0, "y": 0, "across": true}], "w": 4, "h": 1},
			{"words": [{"word": "ERNE", "x": 3, "y": 0, "across": true}], "w": 4, "h": 1},
			{"words": [{"word": "ERNE", "x": 0, "y": 0, "across": true}, {"word": "EMU", "x": 1, "y": 0, "across": false}], "w": 4, "h": 3},
			{"words": [{"word": "ERNE", "x": 0, "y": 0, "across": true}], "w": 40, "h": 40}]:
		expect(not Corner.new().from_dict(broken, Words.has), "damaged data is refused: %s" % str(broken).left(60))
	var odd := Corner.new()
	expect(odd.from_dict({"words": [{"word": "ERNE", "x": 0, "y": 0, "across": true}], "w": 4, "h": 1, "typed": {"0,0": ["Q", true, false, 0], "bad": 3}, "active": 99, "cursor": [50, 50]}, Words.has)
		and odd.cells[Vector2i(0, 0)]["typed"] == "E" and odd.active == 0 and odd.cursor == Vector2i(0, 0), "a locked square can only hold its own letter")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
