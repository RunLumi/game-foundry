extends SceneTree
## The dice stream: pinned values (a saved match must not change), and fair in every way a player could
## notice: numbers, pairs of neighbours, farkles, and the same for every chair.
const Dice = preload("res://scripts/dice.gd")
const R = preload("res://scripts/rules.gd")
const PIN := [[3, 1, 1, 2, 2, 2], [3, 5, 1, 4, 2, 6], [4, 5, 5, 1, 6, 4], [2, 1, 3, 3, 3, 5]]
var failures := 0


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func chi(counts: PackedInt32Array, total: int) -> float:
	var want := float(total) / counts.size()
	var sum := 0.0
	for c in counts:
		sum += (c - want) * (c - want) / want
	return sum


func _initialize() -> void:
	var seen: Array = []
	for who in 2:
		for turn in 2:
			seen.append(Dice.roll(20270102, who, turn, 0, 6))
	expect(seen == PIN, "the stream is the one saved matches use: %s" % [seen])
	expect(Dice.roll(5, 1, 3, 2, 6).slice(0, 4) == Dice.roll(5, 1, 3, 2, 4), "fewer dice are the first of the six")
	for chair in 4:
		var one := PackedInt32Array()
		one.resize(6)
		var two := PackedInt32Array()
		two.resize(36)
		var farkles := 0
		const N := 20000
		for k in N:
			var d := Dice.roll(1000 + k / 50, chair, k % 25, (k / 25) % 2, 6)
			for i in 6:
				one[d[i] - 1] += 1
			two[(d[0] - 1) * 6 + d[5] - 1] += 1
			farkles += 0 if R.has_score(d, R.preset("table")) else 1
		expect(chi(one, N * 6) < 25.0, "chair %d: numbers, chi %.1f" % [chair, chi(one, N * 6)])
		expect(chi(two, N) < 75.0, "chair %d: pairs, chi %.1f" % [chair, chi(two, N)])
		var p := R.bust_probability(6, R.preset("table"))
		expect(absf(farkles - N * p) < 4.5 * sqrt(N * p * (1 - p)), "chair %d: %d farkles, expected %.0f" % [chair, farkles, N * p])
	var seeds := {}
	for i in 200:
		seeds[Dice.new_seed()] = true
	expect(seeds.size() == 200 and seeds.keys().min() > 0 and seeds.keys().max() <= Dice.SEED_MAX, "new matches get new seeds")
	print("test_dice failures=%d" % failures)
	quit(1 if failures else 0)
