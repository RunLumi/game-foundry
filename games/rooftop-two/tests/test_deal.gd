extends SceneTree
## One hand (scripts/deal.gd): the deal, who begins, passing in both ways, rounds, the end, points, another chair,
## saving and taking back; and 1,500 random hands against a referee that keeps its own account.

const Deal = preload("res://scripts/deal.gd")
const Combo = preload("res://scripts/combo.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			print("FAIL: ", what)


func _initialize() -> void:
	dealing()
	passing()
	prices()
	chairs()
	junk()
	random_hands()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func dealing() -> void:
	var twos := [0, 0, 0, 0]
	for s in 2000:
		var h := Deal.hands_of(s)
		if s < 50:
			var all: Array = h[0] + h[1] + h[2] + h[3]
			all.sort()
			expect(all == range(52) and h.all(func(x: Array) -> bool: return x.size() == 13), "thirteen each, every card once")
			expect(Deal.hands_of(s) == h, "a seed always deals the same")
			expect(0 in Deal.deal(s).hand(Deal.deal(s).turn), "the lowest card begins")
		for k in 4:
			twos[k] += h[k].filter(func(c: int) -> bool: return c >= 48).size()
	for k in 4:
		expect(absi(twos[k] - 2000) < 160, "every seat gets a quarter of the twos (%d of 8000)" % twos[k])
	var g = Deal.deal(5)
	expect(not g.can_pass() and not g.pass_by(), "who begins cannot pass")
	var other: Array = g.hand(g.turn).filter(func(c: int) -> bool: return c != 0)
	expect(g.refusal([other[-1]]) == "first" and not g.play([other[-1]]), "the first play holds the lowest card")
	expect(g.options().all(func(o: Array) -> bool: return 0 in o) and g.play([0]), "and may be that card alone")
	expect(g.refusal([0, 1]) in ["size", "none"], "one card is answered by one card")


## A round by hand: who passes, who may come back.
func passing() -> void:
	for locks in [false, true]:
		var g = Deal.deal(11, "hk", locks)
		var a: int = g.turn
		g.play([0])
		g.pass_by()
		expect(g.has_passed((a + 1) % 4) and g.turn == (a + 2) % 4, "the next one is asked")
		var c: Array = g.options()[0]
		g.play(c)
		expect(g.top_seat == (a + 2) % 4 and g.turn == (a + 3) % 4, "the turn goes on from there")
		g.pass_by()
		g.pass_by()
		if locks:
			expect(g.top.is_empty() and g.turn == (a + 2) % 4, "out for the round: nobody is left to ask")
		else:
			expect(not g.top.is_empty() and g.turn == (a + 1) % 4, "who passed may come back")
			g.pass_by()
			expect(g.top.is_empty() and g.turn == (a + 2) % 4, "three passes in a row end the round")
		expect(g.storeys().size() == 2 and not g.can_pass(), "the finished round can be looked at until the next lead")
		g.play(g.options()[0])
		expect(g.storeys().size() == 1, "a new round begins with its first play")


func prices() -> void:
	expect([0, 1, 9, 10, 12, 13].map(func(n: int) -> int: return Deal.price(n)) == [0, 1, 9, 20, 24, 39], "1 a card, double from ten, triple for thirteen")


func chairs() -> void:
	for s in 30:
		var plain = Deal.deal(s)
		for k in range(1, 4):
			var g = Deal.deal(s, "hk", false, k)
			expect(g.dealt[0] == plain.dealt[k] and g.dealt[k] == plain.dealt[0], "the two change cards")
			for o in range(1, 4):
				expect(o == k or g.dealt[o] == plain.dealt[o], "nobody else does")


func junk() -> void:
	var g = Deal.deal(3)
	g.play([0])
	var good: Dictionary = g.to_dict()
	expect(Deal.from_dict(good) != null, "a good hand reads")
	for v in [null, 7, "x", [], {}, NAN, -1, 2.5, [[1, 2]], [[0, [99]]], [[0, ["a"]]], "99999999999999999999999"]:
		expect(Deal.from_dict(v) == null, "junk is no hand: %s" % str(v))
		for k in good:
			var bad := good.duplicate(true)
			bad[k] = v
			var out = Deal.from_dict(bad)
			expect(out == null or k == "plays" and v is Array and v.is_empty(), "%s = %s is refused" % [k, str(v)])


func random_hands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for n in 1500:
		var rules: String = ["hk", "manila"][n % 2]
		var g = Deal.deal(1000 + n, rules, n % 3 == 0, n % 4)
		var left: Array = g.dealt.map(func(h: Array) -> Array: return h.duplicate())
		var before: Array = []
		var steps := 0
		while not g.is_over() and steps < 400:
			steps += 1
			var who: int = g.turn
			var can: Array = g.options()
			before = g.top.duplicate()
			if can.is_empty() or g.can_pass() and rng.randf() < 0.25:
				expect(g.pass_by(), "a pass is allowed when there is something to beat")
			else:
				var c: Array = can[rng.randi_range(0, mini(can.size() - 1, 6))]
				expect(g.play(c), "an option can be played")
				expect(before.is_empty() or Combo.beats(Combo.read(c, rules), before), "and beats the last play")
				for x in c:
					left[who].erase(x)
			expect(left[who] == g.hand(who), "the cards add up")
			if n % 100 == 0:
				var again = Deal.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
				expect(again != null and again.turn == g.turn and again.top == g.top and again.storeys() == g.storeys() and again.hand(0) == g.hand(0), "a saved hand comes back the same")
				var back = g.before_last_of(who)
				expect(back != null and back.turn == who and back.plays.size() == g.plays.size() - 1, "one step back")
		expect(g.is_over() and g.hand(g.winner).is_empty() and g.points()[g.winner] == 0, "the hand ends when one is out")
		expect(range(4).all(func(s: int) -> bool: return g.points()[s] == Deal.price(left[s].size())), "and the cards left are counted")
