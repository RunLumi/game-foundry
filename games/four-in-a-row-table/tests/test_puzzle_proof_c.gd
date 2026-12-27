extends SceneTree
## Puzzles 116 to 132 are proven again with the plain grid rules, which share no code with the
## bitboard search that made and judges them.
const R = preload("res://scripts/rules.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _done(label: String) -> void:
	print("%s: %d checks, %d failures" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


## Can the player to move in `st` win within k of their own moves? Grid rules only.
func _can(st: Dictionary, me: int, k: int) -> bool:
	if not R.winning_cols(st, me).is_empty():
		return true
	if k <= 1:
		return false
	for c in R.legal_cols(st):
		if _keeps(R.drop(st, c), me, k - 1):
			return true
	return false


## `me` has just moved: do they win within k more moves whatever the other side answers?
func _keeps(st: Dictionary, me: int, k: int) -> bool:
	if st["over"]:
		return st["winner"] == me
	if not R.winning_cols(st, R.other(me)).is_empty():
		return false
	var answers := R.legal_cols(st)
	var threats := R.winning_cols(st, me)
	if threats.size() == 1:
		answers = threats  # any other answer loses at once
	for c in answers:
		if not _can(R.drop(st, c), me, k):
			return false
	return not answers.is_empty()


func _check(from: int, to: int) -> void:
	for n in range(from, to + 1):
		var st := Puzzles.start(n)
		var k := Puzzles.goal(n)
		expect(not st.is_empty() and st["turn"] == 1 and not st["over"], "puzzle %d is a legal position with you to move" % n)
		expect(R.winning_cols(st, 1).is_empty() and R.winning_cols(st, 2).is_empty(), "puzzle %d: nobody wins on the very next move" % n)
		var keys: Array = []
		for c in R.legal_cols(st):
			var ok := _keeps(R.drop(st, c), 1, k - 1)
			if ok:
				keys.append(c)
			var v := Puzzles.judge(st, c, k)
			expect(v["ok"] == ok, "puzzle %d column %d: the game's judge agrees with the grid rules" % [n, c])
			if not ok:
				var after := R.drop(R.drop(st, c), v["reply"])
				expect(v["reply"] >= 0 and (after["winner"] == 2 if v["loses"] else not after["over"] and not _can(after, 1, k - 1)),
					"puzzle %d column %d: the named answer really stops it" % [n, c])
		expect(keys.size() == 1 and Puzzles.best(st, k) == keys[0], "puzzle %d has one first move and the hint knows it: %s" % [n, keys])
		expect(not _can(st, 1, k - 1), "puzzle %d cannot be won faster than promised" % n)


func _initialize() -> void:
	_check(116, 132)
	_done("puzzle proof 116-132")
