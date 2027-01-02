extends SceneTree
## The other players (scripts/brain.gd): every move is allowed; they read nothing a person in their seat could not
## see; the same place gives the same move; a winning play is taken; they beat a player who always plays the lowest
## card that is enough; and a step is short, so the screen never waits.

const Deal = preload("res://scripts/deal.gd")
const Brain = preload("res://scripts/brain.gd")
const Combo = preload("res://scripts/combo.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func think(view: Dictionary, tries: int, seed_: int) -> Array:
	var b := Brain.new()
	b.begin(view, tries, seed_)
	while not b.is_done():
		b.step()
	return b.best()


func _initialize() -> void:
	cuts()
	blind()
	strength()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A hand is cut into plays without losing or doubling a card.
func cuts() -> void:
	for s in 300:
		var rules: String = ["hk", "manila"][s % 2]
		var h: Array = Deal.hands_of(s)[0].slice(0, 13 - s % 9)
		var n := 0
		for g in Brain.groups_of(h, rules):
			n += g[0]
			expect(g[0] in [1, 2, 3, 5] and (g[0] == 5 or g[1] in h), "a group is a play")
			expect(g[0] != 2 or g[2] in h and g[2] >> 2 == g[1] >> 2, "a pair knows both cards")
		expect(n == h.size(), "every card is in one group (%d of %d)" % [n, h.size()])


## The hidden cards are changed among the others: nothing the player could see differs, so the move may not either.
func blind() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for s in 40:
		var g = Deal.deal(7000 + s, ["hk", "manila"][s % 2], s % 3 == 0)
		for _k in rng.randi_range(2, 14):
			if g.is_over():
				break
			var can: Array = g.options()
			if can.is_empty() or g.can_pass() and rng.randf() < 0.2 or not g.play(can[0]):
				g.pass_by()
		if g.is_over():
			continue
		var seat: int = g.turn
		var view := Brain.look(g, seat)
		var first := think(view, 12, 5)
		expect(first == think(Brain.look(g, seat), 12, 5), "the same place, the same move")
		var others := range(4).filter(func(o: int) -> bool: return o != seat)
		var pool: Array = g.hand(others[0]) + g.hand(others[1]) + g.hand(others[2])
		pool.reverse()
		var at := 0
		for o in others:
			var n: int = g.hand(o).size()
			g._left[o] = pool.slice(at, at + n)
			at += n
		expect(Brain.look(g, seat) == view and think(Brain.look(g, seat), 12, 5) == first, "other hidden cards change nothing")
		expect(first[0].is_empty() and g.can_pass() or g.refusal(first[0]) == "", "the move is allowed")
	# A single before somebody with one card is the highest, in every strength.
	for s in 30:
		var h: Array = Deal.hands_of(8000 + s)[0].slice(0, 5)
		var played := range(52).filter(func(c: int) -> bool: return not c in h).slice(0, 30)
		var v := {"rules": "hk", "locks": false, "hand": h, "seat": 2, "played": played, "counts": [8, 8, 5, 1], "top": [], "top_seat": 2, "out": [false, false, false, false], "first": false}
		for tries in [0, 3, 30]:
			var c: Array = think(v, tries, s)[0]
			expect(c.size() > 1 or c == [h.max()], "no low single before the last card (%s of %s, %d tries)" % [str(c), str(h), tries])
	# Easy players follow their manners, and those are legal plays.
	for s in 200:
		var g = Deal.deal(9000 + s, ["hk", "manila"][s % 2], s % 3 == 0)
		while not g.is_over():
			var c: Array = think(Brain.look(g, g.turn), 0, 1)[0]
			expect(g.play(c) if not c.is_empty() else g.pass_by(), "a mannerly move is allowed")
			if failures > 20:
				return
	# Going out at once is always taken.
	var w := {"rules": "hk", "locks": false, "hand": [20, 21], "seat": 1, "played": range(20), "counts": [10, 2, 10, 10], "top": Combo.read([4, 5], "hk"),
		"top_seat": 0, "out": [false, false, false, false], "first": false}
	expect(think(w, 8, 1)[0] == [20, 21], "a play that empties the hand is taken")


func strength() -> void:
	var won := 0
	var hands := 90
	var longest := 0
	for n in hands:
		var g = Deal.deal(300 + n)
		var clever := n % 4
		while not g.is_over():
			if g.turn != clever:
				var can: Array = g.options()
				if can.is_empty() or not g.play(can[0]):
					g.pass_by()
				continue
			var b := Brain.new()
			b.begin(Brain.look(g, g.turn), 10, n)
			while not b.is_done():
				var t := Time.get_ticks_usec()
				b.step()
				longest = maxi(longest, Time.get_ticks_usec() - t)
			if b.best()[0].is_empty():
				g.pass_by()
			else:
				g.play(b.best()[0])
		won += 1 if g.winner == clever else 0
	expect(won >= 32, "one thinking player among three who do not think wins more than a quarter (%d of %d)" % [won, hands])
	print("won %d of %d; longest step %.1f ms" % [won, hands, longest / 1000.0])
