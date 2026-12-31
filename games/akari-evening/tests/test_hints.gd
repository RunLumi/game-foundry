extends SceneTree
## Akari hints (pure, no scene): hints alone finish every board, each step agrees with the
## unique solution, crosses are allowed, partial correct states resume cleanly, and mistakes
## are pointed out without changing the board. The scene part lives in its own test.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")

const TEXTS := [
	"This house has one free side left, and it still needs a lamp.",
	"This house needs a lamp on every free side it has left.",
	"Only one square can still light this dark one.",
	"No other square can light this one.",
	"A lamp here would leave this house without enough lamps.",
	"A lamp here would leave that square dark for good.",
	"Suppose a lamp stood here: the lamps after it would not fit.",
	"Suppose this square stayed empty: the lamps after it would not fit.",
	"This lamp does not belong here.",
	"A lamp belongs under this cross.",
	"Every lamp is in place.",
]
const REVEAL_TEXTS := ["A lamp goes here.", "No lamp goes here, so a cross marks it."]
const RULES := ["sides", "only", "short", "cut", "follow"]
const LAMP := 1
const CROSS := 2

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	seed(20261231)
	_run()
	print("hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _solution(index: int) -> Array:
	return Rules.lamps(Factory.reference_solution(index))


## Plays hints from `entries` until none is left. Checks every step; returns the number of steps.
func _chain(label: String, level: Dictionary, entries: Array, solution: Array, cells: int) -> int:
	var steps := 0
	while steps <= cells:
		var hint := Hints.next_hint(level, entries, solution)
		if hint["kind"] == "none":
			break
		if hint["kind"] != "reveal":
			expect(false, "%s: step %d is not a reveal (%s)" % [label, steps, hint["kind"]])
			return steps
		var cell := int(hint["cells"][0])
		var value := int(hint["value"])
		var ok: bool = hint["cells"].size() == 1 and hint["area"].has(cell) and int(entries[cell]) == 0
		ok = ok and (value == LAMP) == solution.has(cell) and (value == LAMP or value == CROSS)
		ok = ok and str(hint["text"]) in TEXTS and str(hint["reveal_text"]) in REVEAL_TEXTS and str(hint["rule"]) in RULES
		if not ok:
			expect(false, "%s: step %d disagrees with the solution or the text contract" % [label, steps])
			return steps
		entries[cell] = value
		steps += 1
	return steps


func _run() -> void:
	# Hints alone finish every board. Each step names a lamp or a cross that agrees with the solution.
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var solution := _solution(index)
		var entries := Rules.blank(level)
		var open: int = int(level["size"]) * int(level["size"]) - level["walls"].size()
		var steps := _chain("level %d" % (index + 1), level, entries, solution, open)
		expect(Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
		expect(steps > 0, "level %d: at least one hint step" % (index + 1))

	# Correct partial states (lamps from the solution, crosses on dark squares) resume cleanly.
	for index in range(0, Factory.COUNT, 5):
		var level := Factory.make(index)
		var solution := _solution(index)
		var open: int = int(level["size"]) * int(level["size"]) - level["walls"].size()
		var dark: Array = []
		for p in range(int(level["size"]) * int(level["size"])):
			if not solution.has(p) and not level["walls"].has(p):
				dark.append(p)
		for trial in range(5):
			var entries := Rules.blank(level)
			var lamps := solution.duplicate()
			lamps.shuffle()
			for lamp in lamps.slice(0, randi_range(0, lamps.size() - 1)):
				entries[int(lamp)] = LAMP
			var crosses := dark.duplicate()
			crosses.shuffle()
			for cell in crosses.slice(0, randi_range(0, crosses.size())):
				if int(entries[int(cell)]) == 0:
					entries[int(cell)] = CROSS
			expect(Rules.valid_entries(level, entries) and Rules.no_collision(level, entries),
				"level %d trial %d: partial state is legal" % [index + 1, trial])
			_chain("level %d trial %d" % [index + 1, trial], level, entries, solution, open)
			expect(Rules.complete(level, entries), "level %d trial %d: hints finish from a partial state" % [index + 1, trial])

	# Mistakes: a lamp off the solution and a cross on a solution lamp are pointed out, board untouched.
	var level0 := Factory.make(0)
	var solution0 := _solution(0)
	var wrong := Rules.blank(level0)
	var walls0 := Rules.wall_map(level0)
	var off := 0
	while solution0.has(off) or walls0.has(off):
		off += 1
	wrong[off] = LAMP
	var before := wrong.duplicate()
	var hint := Hints.next_hint(level0, wrong, solution0)
	expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a lamp off the solution is pointed out")
	expect(hint["text"] == "This lamp does not belong here.", "the wrong-lamp text is the fixed one")
	expect(wrong == before, "pointing out a mistake changes nothing")
	var crossed := Rules.blank(level0)
	crossed[int(solution0[0])] = CROSS
	var cross_hint := Hints.next_hint(level0, crossed, solution0)
	expect(cross_hint["kind"] == "mistake", "a cross on a lamp square is pointed out")
	expect(cross_hint["text"] == "A lamp belongs under this cross.", "the cross-mistake text is the fixed one")
	expect(Hints.next_hint(level0, Rules.blank(level0), solution0)["kind"] == "reveal", "a blank board gets a reveal")
