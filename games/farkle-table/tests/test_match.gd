extends SceneTree
## Whole matches without a screen: 60 random ones under random rules with a save and load at every step,
## the account of dice and choices, the last turn and the other chair.
const R = preload("res://scripts/rules.gd")
const Match = preload("res://scripts/match.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func saved(m: Match) -> Match:
	var n := Match.new()
	expect(n.from_dict(JSON.parse_string(JSON.stringify(m.to_dict(), "", true, true))), "a match loads")
	return n


## The same but for the last digits of a float.
func near(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return absf(float(a) - float(b)) < 1e-6
	if a is Array and b is Array and a.size() == b.size():
		return range(a.size()).all(func(i: int) -> bool: return near(a[i], b[i]))
	if a is Dictionary and b is Dictionary and a.size() == b.size():
		return a.keys().all(func(k: Variant) -> bool: return b.has(k) and near(a[k], b[k]))
	return a == b


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for game in 60:
		var h := {}
		for key in R.CHOICES:
			h[key] = R.CHOICES[key][rng.randi() % R.CHOICES[key].size()]
		h["goal"] = 3000
		var who := [Match.PERSON]
		for i in rng.randi_range(1, 3):
			who.append(rng.randi_range(-1, 2))
		var m := Match.new()
		m.start(h, who, game + 1)
		var before := 0
		for guard in 6000:
			if m.over():
				break
			var ok := m.roll()
			if guard % 7 == 0:
				var copy := saved(m)
				if ok:
					for key in m.to_dict():
						expect(JSON.stringify(copy.to_dict()[key]).left(9000) == JSON.stringify(m.to_dict()[key]).left(9000) or key in ["luck", "slips", "turn_slips", "worst"] and near(copy.to_dict()[key], m.to_dict()[key]), "nothing is lost in a save: %s %s %s" % [key, str(copy.to_dict()[key]).left(90), str(m.to_dict()[key]).left(90)])
				m = copy if ok else m
			if not ok:
				m.farkle()
				continue
			var options: Array = []
			for mask in range(1, 1 << m.dice.size()):
				if R.score(R.subset(m.dice, mask), m.house) > 0:
					options.append(mask)
			var mask: int = options[rng.randi() % options.size()]
			var may := m.can_bank(m.points + R.score(R.subset(m.dice, mask), m.house))
			var want := rng.randf() < 0.5
			var got := m.keep(mask, want)
			expect((got > 0) == (may or not want), "banking is allowed from the opening score on")
			if got > 0 and want:
				before = m.seats[m.seat]["score"]
				var who_was := m.seat
				var p := m.points
				m.bank()
				expect(m.seats[who_was]["score"] == before + p, "banked points are added")
		expect(m.over(), "game %d ends" % game)
		var sums := []
		for i in m.seats.size():
			sums.append(0)
		for e in m.log:
			sums[e[0]] += e[1] - e[2]
		for i in sums.size():
			expect(sums[i] == m.seats[i]["score"], "the turns add up to the score")
		expect(m.seats[m.winner]["score"] >= 3000 or h["strikes"] > 0, "the winner reached the goal")
		for s in m.seats:
			expect(s["score"] <= m.seats[m.winner]["score"], "nobody has more than the winner")
	_last_turn()
	_account()
	_swapped()
	print("test_match checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _last_turn() -> void:
	var h := R.preset("bonus")
	h["goal"] = 3000
	var m := Match.new()
	m.start(h, [-1, 1, -1], 9)
	m.seats[0]["score"] = 2900
	m.seats[1]["score"] = 2950
	for s in m.seats:
		s["on"] = true
	m.points = 200
	m.bank()
	expect(not m.over() and m.is_final() and m.seat == 1 and m.chase() == 200, "the others get one more turn")
	m.points = 150
	m.bank()
	expect(not m.over() and m.seat == 2, "the third one too")
	m.farkle()
	expect(m.winner == 0, "a tie goes to whoever was there first")
	# Chair 3 reaches the goal, chair 4 passes it, chair 1 only equals chair 4.
	m.start(h, [-1, 1, -1, 2], 9)
	m.seat = 2
	for points in [3100, 3600, 3600, 0]:
		m.points = points
		if points > 0:
			m.bank()
		else:
			m.farkle()
	expect(m.winner == 3, "a tie in the last turn goes to whoever had the points first (chair %d)" % (m.winner + 1))


## Points = an average turn for each turn + what the dice brought - what the choices cost.
func _account() -> void:
	for name in ["table", "bonus"]:
		var m := Match.new()
		m.start(R.preset(name), [-1, 3], 77)
		var base := [0.0, 0.0]
		var got := [0.0, 0.0]
		for t in 24:
			var i := m.seat
			if m.is_final() or m.over():
				break
			base[i] += m.odds().worth(6, 0)
			var exact := m.odds()
			var p := 0
			if m.roll():
				while true:
					var d := m.decide() if i == 1 else {"mask": R.best(m.dice, m.house)["mask"], "bank": m.can_bank(m.points + R.best(m.dice, m.house)["score"])}
					m.keep(d["mask"], d["bank"])
					if d["bank"]:
						p = m.points
						m.bank()
						break
					if not m.roll():
						m.farkle()
						break
			else:
				m.farkle()
			got[i] += exact.bank(p)
		for i in 2:
			expect(absf(got[i] - (base[i] + m.luck[i] - m.slips[i])) < 1e-6, "%s: dice and choices add up to the points" % name)
		expect(m.slips[1] < 1e-6, "the one who plays the odds makes no dear choice (%.3f)" % m.slips[1])
		expect(m.slips[0] > 0.0 and not m.worst.is_empty(), "banking at once costs something, and the dearest choice is kept")


func _swapped() -> void:
	var m := Match.new()
	m.start(R.preset("table"), [-1, 0, 2], 321)
	m.start_swapped(2)
	var n := Match.new()
	n.start(R.preset("table"), [-1, 0, 2], 321)
	n.seat = 2
	m.roll()
	n.roll()
	expect(m.dice == n.dice and m.replay, "from the other chair one gets the other one's dice")
