extends SceneTree
## Combinations (scripts/combo.gd) in both rule sets: what is a play, what beats what, and that options() finds an
## answer whenever a slow search over every five cards finds one.

const Combo = preload("res://scripts/combo.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			print("FAIL: ", what)


## "3d 3c" in the given rules, as card numbers.
func cards(text: String, rules: String) -> Array:
	var out: Array = []
	for w in text.split(" ", false):
		var suit := "cdhs".find(w[-1])
		out.append(Combo.RANKS.find(w.left(-1)) * 4 + Combo.ORDER[rules].find(suit))
	return out


func beats(a: String, b: String, rules: String) -> void:
	var x := Combo.read(cards(a, rules), rules)
	var y := Combo.read(cards(b, rules), rules)
	expect(not x.is_empty() and not y.is_empty(), "%s: both are plays: %s / %s" % [rules, a, b])
	expect(Combo.beats(x, y) and not Combo.beats(y, x), "%s: %s beats %s" % [rules, a, b])


func no_play(text: String, rules: String) -> void:
	expect(Combo.read(cards(text, rules), rules).is_empty(), "%s: %s is no play" % [rules, text])


func _initialize() -> void:
	for rules in Combo.ORDER:
		beats("2c", "As", rules)
		beats("4d", "3s", rules)
		beats("9s 9c", "8h 8d", rules)
		beats("5c 5d 5h", "4c 4d 4s", rules)
		beats("3c 4c 5c 6c 7c", "As Ah Ad Ac 9d", rules)
		beats("4s 4h 4d 4c 3d", "Ks Kh Kd Qc Qd", rules)
		beats("3s 3h 3d 4c 4d", "As Js 9s 8s 5s", rules)
		beats("3h 5h 6h 8h 9h", "10c Jd Qh Ks Ac", rules)
		beats("9c 9d 9s 4c 4d", "8c 8d 8s Kc Kd", rules)
		beats("4c 5d 6h 7s 8c", "3c 4d 5h 6s 7c", rules)
		for t in ["3c 4c", "3c 3d 4h", "3c 3d 3h 3s", "3c 4d 5h 6s", "3c 3d 4h 4s 5c", "3c 4d 5h 6s 8c", "Qc Kd Ah 2s 3c", "Kc Ad 2h 3s 4c", ""]:
			no_play(t, rules)
		expect(Combo.read([0, 0], rules).is_empty() and not Combo.beats(Combo.read([5], rules), Combo.read([0, 1], rules)), "%s: a card counts once; sizes do not mix" % rules)
	# Hong Kong: diamonds, clubs, hearts, spades; a flush by its highest card; A2345 on top, then 23456.
	beats("3c", "3d", "hk")
	beats("3s", "3h", "hk")
	beats("9s 9d", "9h 9c", "hk")
	beats("2d Jd 7d 5d 3d", "As Js 10s 7s 6s", "hk")
	beats("As 9s 7s 5s 3s", "Ah Kh 7h 5h 4h", "hk")
	beats("Ac 2d 3h 4s 5c", "2c 3d 4h 5s 6c", "hk")
	beats("2c 3d 4h 5s 6c", "10c Jd Qh Ks Ac", "hk")
	beats("Ac 2s 3h 4s 5c", "Ad 2c 3c 4d 5s", "hk")
	no_play("Jc Qd Kh As 2c", "hk")
	# Manila: clubs, spades, hearts, diamonds; a flush by its suit first; JQKA2 on top, no straight round the corner.
	beats("3d", "3h", "manila")
	beats("3s", "3c", "manila")
	beats("3d 4d 6d 8d 9d", "2h Ah Jh 9h 4h", "manila")
	beats("Jc Qd Kh As 2c", "10c Jd Qh Ks Ac", "manila")
	no_play("Ac 2d 3h 4s 5c", "manila")
	no_play("2c 3d 4h 5s 6c", "manila")
	names()
	search()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func names() -> void:
	for rules in Combo.ORDER:
		var seen := {}
		for c in 52:
			seen[Combo.face(c, rules)] = true
		expect(seen.size() == 52, "%s: every card has its own face" % rules)
	expect(Combo.face(0, "hk") == 13 + 1 and Combo.face(0, "manila") == 1, "the lowest card: three of diamonds, three of clubs")
	expect(Combo.face(51, "hk") == 39 and Combo.face(51, "manila") == 13, "the highest: two of spades, two of diamonds")


## Every play options() offers is legal, and it offers one whenever there is one.
func search() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 220:
		var rules: String = ["hk", "manila"][n % 2]
		var pack := range(52)
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = pack[i]
			pack[i] = pack[j]
			pack[j] = t
		var hand: Array = pack.slice(0, rng.randi_range(5, 11))
		var size: int = [1, 2, 3, 5, 5, 5][n % 6]
		var top: Array = []
		for _k in 400:
			pack.shuffle()
			top = Combo.read(pack.slice(0, size), rules)
			if not top.is_empty():
				break
		if top.is_empty():
			top = Combo.read(cards("10c Jd Qh Ks Ac", rules), rules)
		var offered := Combo.options(hand, top, rules)
		for o in offered:
			expect(Combo.beats(Combo.read(o, rules), top) and o.all(func(c: int) -> bool: return c in hand), "an option is legal")
		expect(offered.is_empty() == not _slow(hand, top, rules), "%s: options() finds an answer when there is one (%s over %s)" % [rules, str(hand), str(top)])
		var free := Combo.options(hand, [], rules)
		for i in free.size():
			expect(free.find(free[i]) == i, "nothing is offered twice")
		expect(hand.all(func(c: int) -> bool: return [c] in free), "every card can be led")


func _slow(hand: Array, top: Array, rules: String) -> bool:
	for mask in 1 << hand.size():
		var pick: Array = []
		for i in hand.size():
			if mask & (1 << i):
				pick.append(hand[i])
		if pick.size() == top[1] and Combo.beats(Combo.read(pick, rules), top):
			return true
	return false
