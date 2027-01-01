extends SceneTree
## The rules on every paper of version 1.0 (one answer, every step can be explained) and on small cases.

const Check = preload("res://tests/check.gd")
const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")
const Old = preload("res://scripts/old_papers.gd")

var t := Check.new()


func _initialize() -> void:
	small_cases()
	var seen := {}
	t.that(Old.PAPERS.size() == 390, "24 warm-ups, 46 classics and 320 days are kept")
	for i in Old.PAPERS.size():
		var p := Papers.open(str(i))
		t.that(not seen.has(str(p["words"])), "%d: no list twice" % i)
		seen[str(p["words"])] = true
		t.that(not -1 in p["answer"], "%d: the answer uses the list" % i)
		t.that(Rules.complete(p, p["answer"]), "%d: the answer is complete" % i)
		t.that(answers(p, Rules.blank(p)) == 1, "%d: one answer" % i)
		solve(p)
	t.finish(self, "rules")


## Plain search that knows nothing of the reasons.
func answers(p: Dictionary, placed: Array) -> int:
	var slot := placed.find(-1)
	if slot < 0:
		return 1
	var n := 0
	for w in p["words"].size():
		if w in placed:
			continue
		var next := placed.duplicate()
		next[slot] = w
		if not Rules.letters(p, next).is_empty():
			n += answers(p, next)
	return n


func solve(p: Dictionary) -> void:
	var placed := Rules.blank(p)
	for _k in placed.size():
		var s := Rules.advice(p, placed)
		t.that(s["word"] == p["answer"][s["slot"]], "%s: advice is right" % p["id"])
		placed[s["slot"]] = s["word"]
	t.that(Rules.advice(p, placed)["kind"] == "done", "%s: solved by advice" % p["id"])


func small_cases() -> void:
	# CAT across, CUP and TEN down from its ends, PAN along the bottom
	var p := Rules.make("x", 3, "CATU#EPAN", ["CAT", "CUP", "PAN", "TEN"], -1, [])
	t.that(p["slots"] == [[0, 1, 2], [6, 7, 8], [0, 3, 6], [2, 5, 8]], "slots: rows first, then columns")
	t.that(p["answer"] == [0, 2, 1, 3], "answer by place")
	t.that(Rules.is_across(p["slots"][0]) and not Rules.is_across(p["slots"][2]), "directions")
	t.that(Rules.fits(p, [-1, -1, -1, -1], 0) == [0, 1, 2, 3], "everything fits a clean page")
	t.that(Rules.fits(p, [0, -1, -1, -1], 2) == [1], "only CUP begins with C once CAT is used")
	t.that(Rules.fits(p, [0, -1, 1, -1], 0) == [0], "a place keeps its own word as fitting")
	t.that(Rules.letters(p, [0, -1, 3, -1]).is_empty(), "TEN cannot begin where CAT has its C")
	t.that(Rules.letters(p, [0, 0, -1, -1]).is_empty(), "no word twice")
	t.that(Rules.letters(p, [0, -1]).is_empty(), "a page of another shape is refused")
	t.that(Rules.around(p, [0, -1, 1, -1], 0) == ["C", "", ""], "around: crossing letters, not its own")
	t.that(Rules.crossings(p, 0) == [[2, 0, 0], [3, 2, 0]], "crossings")
	t.that(not Rules.complete(p, [0, 2, 1, -1]) and Rules.complete(p, [0, 2, 1, 3]), "complete")
	t.that(Rules.advice(p, [1, -1, -1, -1])["kind"] == "wrong", "a fitting word in the wrong place is named")
	var with_start := Rules.make("y", 3, "CATU#EPAN", ["CAT", "CUP", "PAN", "TEN"], 0, [])
	t.that(Rules.blank(with_start) == [0, -1, -1, -1], "the printed word stands on a clean page")
	t.that(Rules.advice(with_start, [0, -1, -1, -1], 3) == {"kind": "only_word", "slot": 3, "word": 3}, "the chosen place comes first")
