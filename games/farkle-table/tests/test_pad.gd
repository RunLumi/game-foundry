extends SceneTree
## The score pad: real turns entered by hand, refused entries, 300 random games where every step is taken
## back to the start and where a save in the middle changes nothing.
const R = preload("res://scripts/rules.gd")
const Pad = preload("res://scripts/pad.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func enter(p: Pad, faces: Array) -> void:
	for f in faces:
		p.add(f)


func plain(p: Pad) -> Dictionary:
	var d := p.to_dict().duplicate(true)
	d.erase("undo")
	return d


func _initialize() -> void:
	var p := Pad.new()
	p.start(R.preset("table"), ["Ann", "Bo", "Cy"])
	enter(p, [1])
	expect(p.total() == 100, "a one is a hundred")
	p.roll_on()
	expect(p.thrown() == 5, "five dice are left")
	enter(p, [1, 1])
	expect(p.total() == 300, "ones of two rolls are no three of a kind")
	p.add(3)
	expect(not p.roll_ok() and not p.bank(), "a three alone does not score and cannot be banked")
	p.take_back()
	expect(p.bank() and p.seats[0]["score"] == 300 and p.seat == 1, "banked for the first player")
	enter(p, [1, 2, 3, 4, 5, 6])
	expect(p.total() == 1500 and not p.can_add(), "a straight, and no seventh die")
	p.roll_on()
	expect(p.thrown() == 6, "all six scored: six new ones")
	p.farkle()
	expect(p.seats[1]["score"] == 0 and p.seat == 2, "a farkle gives nothing")
	p.type_points(500)
	p.type_points(50)
	expect(p.bank() and p.seats[2]["score"] == 550, "points typed as a number")
	expect(p.as_text("F") == "Ann\tBo\tCy\n300\tF\t550\n= 300\t0\t550", "the pad as text: " + p.as_text("F"))
	p.take_back()
	p.take_back()
	p.take_back()
	p.take_back()
	expect(p.seat == 1 and p.total() == 1500, "a farkle can be taken back")
	var b := Pad.new()
	b.start(R.preset("bonus"), ["A", "B"])
	b.type_points(450)
	expect(not b.bank(), "under the opening score nothing can be banked")
	b.type_points(50)
	expect(b.bank(), "with 500 one is on the board")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for game in 300:
		var h := {}
		for key in R.CHOICES:
			h[key] = R.CHOICES[key][rng.randi() % R.CHOICES[key].size()]
		h["goal"] = 3000
		var g := Pad.new()
		var names := []
		for i in rng.randi_range(1, 8):
			names.append("P%d" % i)
		g.start(h, names)
		var states := [plain(g)]
		for step in 60:
			var depth := g.undo.size()
			match rng.randi() % 6:
				0, 1, 2: g.add([1, 5, 1, 5, 2, 6][rng.randi() % 6])
				3: g.roll_on()
				4: g.type_points([50, 100, 500, 1000][rng.randi() % 4])
				5:
					if rng.randf() < 0.3 or not g.bank():
						if rng.randf() < 0.5:
							g.farkle()
			if g.undo.size() > depth:
				states.append(plain(g))
			elif depth < Pad.MAX_UNDO:
				expect(plain(g) == states[-1], "a refused step changes nothing")
			if step % 20 == 19:
				var n := Pad.new()
				expect(n.from_dict(JSON.parse_string(JSON.stringify(g.to_dict()))), "the pad loads")
				expect(plain(n) == plain(g) and n.undo.size() == g.undo.size(), "nothing is lost in a save")
				g = n
		while g.take_back():
			states.pop_back()
			expect(plain(g) == states[-1], "taking back gives the state before")
		expect(states.size() == 1, "everything can be taken back (%d left)" % states.size())
	for junk in [null, [], {"seats": []}, {"seats": [1]}, {"seats": [{}], "rolls": [[9]], "undo": [3]}]:
		var n := Pad.new()
		n.start(R.preset("table"), ["A"])
		n.from_dict(junk)
		expect(n.total() == 0, "junk does no harm")
	print("test_pad checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
