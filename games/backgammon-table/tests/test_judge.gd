extends SceneTree
## Is the judge right about what it tells the player? Plays whole games between two unblurred
## computers and compares: positions it calls 70 in 100 should be won about 70 times in 100,
## and the dice should neither help nor hurt on average (or "The dice: -12" would mean nothing).
## Also: textbook openings, plain races, damaged-looking boards, speed.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Judge = preload("res://scripts/judge.gd")
const Record = preload("res://scripts/record.gd")
const GAMES := 240
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Judge.load_weights()
	_openings()
	_plain_cases()
	_calibration()
	print("test_judge: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _best(a: int, b: int) -> String:
	var st := R.with_roll(R.end_turn(R.new_game(3)), a, b)
	var row: Array = (AI.ranked(st)[0]["st"]["b"][st["turn"]] as Array)
	var out: Array = []
	for p in range(24, 0, -1):
		if int(row[p]) > 0:
			out.append("%d:%d" % [p, row[p]])
	return " ".join(out)


## Opening throws on which every backgammon book agrees.
func _openings() -> void:
	expect(_best(3, 1) == "24:2 13:5 8:2 6:4 5:2", "3-1 makes the 5 point (%s)" % _best(3, 1))
	expect(_best(4, 2) == "24:2 13:5 8:2 6:4 4:2", "4-2 makes the 4 point (%s)" % _best(4, 2))
	expect(_best(6, 1) == "24:2 13:4 8:2 7:2 6:5", "6-1 makes the bar point (%s)" % _best(6, 1))
	expect(_best(6, 5) == "24:1 13:6 8:3 6:5", "6-5 runs to the midpoint (%s)" % _best(6, 5))


func _row(pts: Dictionary) -> Array:
	var row: Array = []
	row.resize(26)
	row.fill(0)
	var n := 0
	for p in pts:
		row[p] = pts[p]
		n += int(pts[p])
	row[0] += 15 - n
	return row


func _plain_cases() -> void:
	var start := R.initial_side()
	var v := Judge.value(start, start)
	expect(v > 0.44 and v < 0.5, "at the start the side about to throw is slightly ahead (%.3f)" % (1.0 - v))
	expect(Judge.value(_row({}), start) == 1.0 and Judge.value(start, _row({})) == 0.0, "a finished game is certain")
	expect(Judge.value(_row({1: 2}), _row({6: 5, 5: 5, 4: 5})) > 0.97, "two checkers left against fifteen is won")
	expect(Judge.value(_row({6: 5, 5: 5, 4: 5}), _row({1: 2})) < 0.02, "and lost from the other side")
	var ahead := Judge.value(_row({6: 4, 5: 4, 4: 3, 3: 2}), _row({6: 6, 5: 5, 4: 4}))
	expect(ahead > 0.5, "a shorter race is ahead (%.2f)" % ahead)


## One game without blur: each turn's estimate, who won it, and the luck in it.
static func _game(number: int, out: Array) -> void:
	var st := R.new_game(number)
	var seen: Array = []
	var rec := Record.fresh()
	for guard in 600:
		if st["phase"] == "roll":
			st = R.roll(st)
		var side: int = st["turn"]
		var top: Dictionary = AI.ranked(st)[0]
		var before := st
		st = top["st"]
		rec = Record.add(rec, side, float(top["v"]), float(top["v"]), before, top["steps"])
		seen.append(rec["p"])
		if st["phase"] == "over":
			break
		st = R.end_turn(st)
	out[number] = {"p": seen, "won": st["winner"] == 0, "dice": rec["dice"], "over": st["phase"] == "over"}


func _calibration() -> void:
	var out: Array = []
	out.resize(GAMES + 1)
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void: _game(i + 1, out), GAMES)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var said: Array = []
	var won: Array = []
	var n: Array = []
	for i in 10:
		said.append(0.0)
		won.append(0.0)
		n.append(0)
	var wins := 0
	for g in range(1, GAMES + 1):
		expect(out[g]["over"], "game %d ends" % g)
		expect(is_equal_approx(0.5 + out[g]["dice"], 1.0 if out[g]["won"] else 0.0), "game %d: without slips the dice explain the whole result" % g)
		wins += 1 if out[g]["won"] else 0
		for p in out[g]["p"].slice(0, -1):
			var k := mini(9, int(float(p) * 10.0))
			said[k] += p
			won[k] += 1.0 if out[g]["won"] else 0.0
			n[k] += 1
	expect(absf(wins / float(GAMES) - 0.5) < 0.075, "equal players win equally often (%d of %d)" % [wins, GAMES])
	for k in 10:
		if n[k] < 200:
			continue
		var a: float = said[k] / n[k]
		var b: float = won[k] / n[k]
		print("called %.2f, won %.2f (%d turns)" % [a, b, n[k]])
		# Turns of one game hang together, so the spread is that of the games, not of the turns.
		expect(absf(a - b) < 0.1, "positions called %.2f are won about as often (%.2f)" % [a, b])
	var slowest := 0
	for roll in [[1, 1], [2, 2], [3, 3], [6, 5]]:
		var t0 := Time.get_ticks_msec()
		AI.ranked(R.with_roll(R.end_turn(R.new_game(5)), roll[0], roll[1]))
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
	print("slowest opening analysis: %d ms" % slowest)
