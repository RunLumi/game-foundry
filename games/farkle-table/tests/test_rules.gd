extends SceneTree
## Scoring, checked against a second scorer written another way (it tries every way to cut the dice into
## combinations), on every multiset of one to six dice under both rule sets and 60 random ones.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Every way to use all the dice: take one combination that holds the first die, then the rest.
func other(dice: Array, h: Dictionary) -> int:
	if dice.is_empty():
		return 0
	var best := -1
	if dice.size() == 6:
		var sorted := dice.duplicate()
		sorted.sort()
		var s := sorted
		if s == [1, 2, 3, 4, 5, 6]:
			best = maxi(best, h["straight"])
		if s[0] == s[1] and s[2] == s[3] and s[4] == s[5] and s[1] != s[2] and s[3] != s[4]:
			best = maxi(best, h["pairs"])
		if s[0] == s[2] and s[3] == s[5] and s[2] != s[3]:
			best = maxi(best, h["triplets"])
		for cut in [[0, 4, 4, 2], [2, 4, 0, 2]]:
			if s.slice(cut[0], cut[0] + 4).count(s[cut[0]]) == 4 and s[cut[2]] == s[cut[2] + 1] and s[cut[0]] != s[cut[2]]:
				best = maxi(best, h["fourtwo"])
	var d: int = dice[0]
	if d == 1 or d == 5:
		var rest := other(dice.slice(1), h)
		if rest >= 0:
			best = maxi(best, rest + (100 if d == 1 else 50))
	for n in range(3, dice.count(d) + 1):
		var left := dice.duplicate()
		for i in n:
			left.erase(d)
		var three: int = h["ones"] if d == 1 else 100 * d
		var value: int = three * (n - 2)
		if h["more"] == "double":
			value = three * int(pow(2, n - 3))
		elif h["more"] == "fixed" and n > 3:
			value = (n - 3) * 1000
		var rest := other(left, h)
		if rest >= 0:
			best = maxi(best, rest + value)
	return best


func _initialize() -> void:
	var table := R.preset("table")
	# What version 1.0 played, number for number.
	for row in [[[1], 100], [[5], 50], [[1, 1, 1], 1000], [[2, 2, 2], 200], [[3, 3, 3, 3], 600], [[1, 2, 3, 4, 5, 6], 1500],
			[[2, 2, 3, 3, 4, 4], 1500], [[2, 2, 2, 2, 3, 3], 0], [[2], 0], [[1, 5, 3], 0], [[], 0], [[1, 1, 1, 1, 1, 1], 4000],
			[[2, 2, 2, 3, 3, 3], 500], [[0], 0], [[7], 0], [["1"], 0]]:
		expect(R.score(row[0], table) == row[1], "table rules: %s gives %d, not %d" % [row[0], row[1], R.score(row[0], table)])
	var bonus := R.preset("bonus")
	for row in [[[1, 1, 1], 300], [[4, 4, 4, 4], 1000], [[2, 2, 2, 2, 2], 2000], [[6, 6, 6, 6, 6, 6], 3000], [[2, 2, 2, 3, 3, 3], 2500],
			[[2, 2, 2, 2, 3, 3], 1500], [[1, 1, 1, 1, 5], 1050]]:
		expect(R.score(row[0], bonus) == row[1], "bonus rules: %s gives %d, not %d" % [row[0], row[1], R.score(row[0], bonus)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var houses := [table, bonus]
	for i in 60:
		var h := {}
		for key in R.CHOICES:
			h[key] = R.CHOICES[key][rng.randi() % R.CHOICES[key].size()]
		houses.append(h)
		expect(R.clean(JSON.parse_string(JSON.stringify(h))) == h, "rules survive a save")
	for h in houses:
		for n in range(1, 7):
			_walk(n, 1, [], h)
	# Farkle chances, counted over every ordered roll.
	for pairs in [1500, 0]:
		var h := R.preset("table")
		h["pairs"] = pairs
		for n in range(1, 7):
			var bust := 0
			for code in int(pow(6, n)):
				var dice: Array = []
				var c := code
				for i in n:
					dice.append(c % 6 + 1)
					c /= 6
				if not R.has_score(dice, h):
					bust += 1
			expect(is_equal_approx(bust / pow(6, n), R.bust_probability(n, h)), "%d dice, pairs %d: %d farkles" % [n, pairs, bust])
	expect(R.preset_of(table) == "table" and R.preset_of(bonus) == "bonus", "presets are recognised")
	var own := R.preset("table")
	own["goal"] = 3000
	expect(R.preset_of(own) == "table", "the goal does not make rules your own")
	own["open"] = 500
	expect(R.preset_of(own) == "", "an opening score does")
	for junk in [null, 7, [], {"goal": 1, "more": 5, "ones": "x", "open": 500.5}]:
		expect(R.clean(junk) == table, "junk gives the table's rules: %s" % [junk])
	print("test_rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _walk(n: int, from: int, dice: Array, h: Dictionary) -> void:
	if dice.size() < n:
		for d in range(from, 7):
			_walk(n, d, dice + [d], h)
		return
	var want := maxi(0, other(dice, h))
	var split := R.best_split(dice, h)
	expect(split["points"] == want, "%s under %s: %d, second scorer %d" % [dice, h, split["points"], want])
	var sum := 0
	for part in split["parts"]:
		sum += part["points"]
	expect(sum == split["points"], "the parts add up: %s" % [dice])
	var any := false
	var usable: Array = []
	usable.resize(n)
	usable.fill(false)
	for mask in range(1, 1 << n):
		if R.score(R.subset(dice, mask), h) > 0:
			any = true
			for i in n:
				if mask & (1 << i):
					usable[i] = true
	expect(R.has_score(dice, h) == any, "%s under %s: farkle or not" % [dice, h])
	expect(not any or R.scoring(dice, h) == usable, "%s under %s: dice that can score" % [dice, h])
