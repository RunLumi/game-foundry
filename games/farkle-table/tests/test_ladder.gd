extends SceneTree
## How strong the computers are, in matches to 10,000 under the table's rules.
const R = preload("res://scripts/rules.gd")
const Match = preload("res://scripts/match.gd")
var failures := 0


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func play(m: Match, seat_rule: Callable) -> void:
	for guard in 20000:
		if m.over():
			return
		if not m.roll():
			m.farkle()
			continue
		while true:
			var d: Dictionary = seat_rule.call(m)
			expect(m.keep(d["mask"], d["bank"]) > 0, "the choice is allowed")
			if d["bank"]:
				m.bank()
				break
			if not m.roll():
				m.farkle()
				break
	expect(false, "a match ends")


func _initialize() -> void:
	_ladder()
	print("test_ladder failures=%d" % failures)
	quit(1 if failures else 0)


func _ladder() -> void:
	var table := []
	for pair in [[0, 1], [1, 2], [0, 3], [1, 3], [2, 3]]:
		var wins := 0
		const N := 60
		for k in N:
			var m := Match.new()
			var h := R.preset("table")
			h["goal"] = 10000
			m.start(h, [-1, pair[1]], 5000 + k)
			m.brains[0] = pair[0]
			if k % 2 == 1:
				m.brains = [pair[1], pair[0]]
			play(m, func(x: Match) -> Dictionary: return x.decide())
			if m.brains[m.winner] == pair[1]:
				wins += 1
		table.append("%s beats %s %d of %d" % [["Cora", "Sam", "Ben", "Vera"][pair[1]], ["Cora", "Sam", "Ben", "Vera"][pair[0]], wins, N])
		if pair[1] == 3:
			expect(wins > N * 0.35, "playing the odds is not worse: " + table[-1])
	print("; ".join(table))
