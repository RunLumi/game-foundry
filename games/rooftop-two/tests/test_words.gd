extends SceneTree
## The reason a hint gives (scripts/words.gd) is true: each is checked against the real cards, also those the
## player cannot see, over many hands in both rule sets.

const Deal = preload("res://scripts/deal.gd")
const Combo = preload("res://scripts/combo.gd")
const Words = preload("res://scripts/words.gd")

var checks := 0
var failures := 0
var said := {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for s in 500:
		var g = Deal.deal(20000 + s, ["hk", "manila"][s % 2])
		var guard := 0
		while not g.is_over() and guard < 300:
			guard += 1
			var can: Array = g.options()
			if g.turn == 0:
				for c in can.slice(0, 3) + can.slice(-2) + ([[]] if g.can_pass() else []):
					_check(g, c)
			if can.is_empty() or g.can_pass() and rng.randf() < 0.2:
				g.pass_by()
			else:
				g.play(can[rng.randi_range(0, mini(3, can.size() - 1))])
	for k in ["out", "free", "bell", "high", "five", "cheap", "low", "pass", "nothing", "tried"]:
		expect(said.get(k, 0) > 0, "\"%s\" came up" % k)
	print("checks=%d failures=%d %s" % [checks, failures, str(said)])
	quit(1 if failures > 0 else 0)


func _check(g, c: Array) -> void:
	var why := Words.reason(g, c, 60, 0.5).get_slice(" ", 0)
	said[why] = said.get(why, 0) + 1
	var r := Combo.read(c, g.rules)
	var hand: Array = g.hand(0)
	match why:
		"out":
			expect(c.size() == hand.size(), "these are the last cards")
		"free":
			for s in [1, 2, 3]:
				expect(Combo.options(g.hand(s), r, g.rules).is_empty(), "nobody can beat %s, but seat %d can" % [str(c), s])
		"bell", "high":
			expect([1, 2, 3].any(func(s: int) -> bool: return g.hand(s).size() == 1), "somebody has one card left")
			expect(c.size() > 1 and g.top.is_empty() if why == "bell" else c == [hand.max()], "more than one is led, or the highest is played")
		"five":
			expect(c.size() == 5, "five cards")
		"cheap":
			for o in g.options():
				expect(Combo.read(o, g.rules)[2] >= r[2], "nothing lower is enough")
		"low":
			expect(c == [hand.min()] and g.top.is_empty(), "the lowest card, with the lead")
		"nothing":
			expect(g.options().is_empty(), "nothing beats it")
		"pass":
			expect(c.is_empty() and not g.options().is_empty(), "a pass by choice")
