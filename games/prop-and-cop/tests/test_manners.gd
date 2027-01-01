extends SceneTree
## The computer players behave as at a card table (scripts/brain.gd): in many whole hands the last player never takes
## a trick from his own side, nobody throws a high card where a lower one of the suit does as well, and aces are not
## thrown away; and the six deals in which a review on 2027-01-01 caught them stay right.

const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")

const WHO := ["ted", "winnie", "arthur", "ted"]
## [seed, dealer, cards played, the card that was wrong]
const CAUGHT := [[20058, 2, 15], [20113, 1, 1], [20005, 1, 35], [20021, 1, 27], [20003, 3, 23], [20009, 1, 2]]

var checks := 0
var failures := 0
var thrown := 0
var led := 0
var discards := 0
var leads := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			print("FAIL: ", what)


func _initialize() -> void:
	for row in CAUGHT:
		_hand(row[0], row[1], 16)
	var from := Time.get_ticks_msec()
	var n := 0
	while n < 150 and Time.get_ticks_msec() - from < 40000:
		_hand(20000 + n * 3, n % 4, [5, 16, 40][n % 3] if n % 3 != 2 else 24)
		n += 1
	print("%d hands; aces thrown away %d of %d discards; aces and kings led into a misère %d of %d leads" % [n, thrown, discards, led, leads])
	expect(n >= 40, "enough hands (%d)" % n)
	expect(thrown <= discards * 0.03, "aces are rarely thrown away (%d of %d)" % [thrown, discards])
	expect(led <= maxi(1, leads / 12), "a misère is attacked with low cards (%d of %d)" % [led, leads])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _hand(seed_: int, dealer: int, tries: int) -> void:
	var h = Hand.deal(seed_, dealer)
	while h.phase != "over":
		var b := Brain.new()
		b.begin(Brain.look(h, h.turn), tries, hash("%d/%d/%d/%d" % [h.seed_value, h.bids.size(), h.plays.size(), h.trumps]))
		while not b.is_done():
			b.step()
		var m: int = b.best(Brain.NERVE[WHO[h.turn]])[0]
		match h.phase:
			"bid":
				h.say(m)
			"suit":
				h.name_trumps(m)
			"play":
				_look_at(h, m, "%d/%d after %d" % [seed_, dealer, h.plays.size()])
				h.play(m)


func _look_at(h, c: int, where: String) -> void:
	var on: Array = h.trick()
	var legal: Array = h.legal(h.turn)
	if h.is_misere():
		if on.is_empty() and h.turn != h.declarer:
			leads += 1
			led += 1 if c % 13 >= 11 and legal.any(func(x: int) -> bool: return x % 13 < 8) else 0
		return
	if on.is_empty():
		return
	var best: Array = Hand.winner_of(on, h.trumps)
	var takes := Hand.beats(c, best[1], h.trumps)
	var gives: Array = legal.filter(func(x: int) -> bool: return not Hand.beats(x, best[1], h.trumps))
	if on.size() == 3 and h.same_side(best[0], h.turn):
		expect(not takes or gives.is_empty(), where + ": the last player leaves his own side the trick")
	if not takes:
		expect(not gives.any(func(x: int) -> bool: return x / 13 == c / 13 and x < c and _apart(h, x, c)), where + ": the lowest card is enough")
		if on[0][1] / 13 != c / 13:
			discards += 1
			thrown += 1 if c % 13 == 12 and gives.any(func(x: int) -> bool: return x % 13 < 9 and x / 13 != h.trumps) else 0


## Two cards are not the same when somebody else may hold one between them.
func _apart(h, low: int, high: int) -> bool:
	var gone: Array = h.plays.map(func(p: Array) -> int: return p[1]) + h.hand(h.turn)
	return range(low + 1, high).any(func(x: int) -> bool: return not x in gone)
