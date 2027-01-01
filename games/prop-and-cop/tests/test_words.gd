extends SceneTree
## What the hint says is true (scripts/words.gd › reason): every reason is checked here against the rules, by other
## means than the code that gives it, in several hundred places of real hands.

const Hand = preload("res://scripts/hand.gd")
const Words = preload("res://scripts/words.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			print("FAIL: ", what)


func _initialize() -> void:
	var seen := {}
	for n in 260:
		var g = Hand.deal(4000 + n, n / 6 % 4)
		var opening: Array = [[], [3], [4], [1, 2], [7], [5]][n % 6]
		for b in opening:
			if g.phase == "bid" and b in g.options(g.turn):
				g.say(b)
		while g.phase == "bid" and not opening.is_empty():
			g.say(0)
		while g.phase != "over":
			if g.phase == "play" and g.turn == 0:
				for c in g.legal(0):
					var why: String = Words.reason(g, c, 60)
					seen[why] = seen.get(why, 0) + 1
					_check(g, c, why)
			_move(g)
	print("reasons: ", seen)
	expect(seen.size() == 7, "every reason came up (%d)" % seen.size())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _move(g) -> void:
	match g.phase:
		"bid":
			g.say(0)
		"suit":
			g.name_trumps(2)
		"play":
			g.play(g.legal(g.turn)[g.plays.size() * 7 % g.legal(g.turn).size()])


## Who has the trick when c is played now and the others add these cards.
func _taker(g, c: int, more: Array) -> int:
	var on: Array = g.trick() + [[0, c]]
	for i in more.size():
		on.append([(i + 1) % 4, more[i]])
	return Hand.winner_of(on, g.trumps)[0]


func _check(g, c: int, why: String) -> void:
	var what := "%s of %s (%s)" % [Words.card(c), str(g.trick()), why]
	match why:
		"only":
			expect(g.legal(0) == [c], what)
		"top":
			# Not even the real cards of those who come after can take it.
			var left: int = 3 - g.trick().size()
			expect(_taker(g, c, []) == 0, what)
			for k in left:
				for x in g.hand(k + 1):
					expect(not Hand.beats(x, c, g.trumps), what + " but there is " + Words.card(x))
		"cheap":
			expect(g.trick().size() == 3 and _taker(g, c, []) == 0, what)
			for x in g.legal(0):
				expect(x == c or Hand.suit(x) != Hand.suit(c) or x > c or _taker(g, x, []) != 0, what + " but " + Words.card(x) + " is enough")
		"side":
			var w := _taker(g, c, [])
			expect(w != 0 and (w in [g.declarer, g.partner]) == (0 in [g.declarer, g.partner]), what)
			for x in g.legal(0):
				expect(x >= c or Hand.suit(x) != Hand.suit(c) or _taker(g, x, []) == 0, what + ": a lower one would do")
		"under":
			expect(g.declarer == 0 and g.is_misere() and _taker(g, c, []) != 0, what)
			for x in g.legal(0):
				expect(x <= c or _taker(g, x, []) == 0 or Hand.suit(x) != Hand.suit(c), what)
		"lost":
			var now: int = Hand.winner_of(g.trick(), g.trumps)[0]
			expect((now in [g.declarer, g.partner]) != (0 in [g.declarer, g.partner]), what + ": the others have it")
			for x in g.legal(0):
				expect(_taker(g, x, []) != 0, what)
