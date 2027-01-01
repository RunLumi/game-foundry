extends SceneTree
## The other players (scripts/brain.gd): they only ever do what the rules allow; they choose the same when the cards
## they cannot see are dealt differently, so they do not peek; imagined deals fit what has been seen; they find plain
## wins; and over many hands their contracts are neither hopeless nor safe.

const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")

const WHO := ["ted", "winnie", "arthur", "ted"]
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	tables()
	plain_wins()
	no_peeking()
	imagined()
	whole_hands()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _think(h, seat: int, tries: int, seed_: int, nerve: float = 0.55) -> int:
	var b := Brain.new()
	b.begin(Brain.look(h, seat), tries, seed_)
	while not b.is_done():
		b.step()
	return b.best(nerve)[0]


func _move(h, tries: int, seed_: int) -> void:
	var seat: int = h.turn
	var m := _think(h, seat, tries, seed_, Brain.NERVE[WHO[seat]])
	match h.phase:
		"bid":
			expect(h.say(m), "a bid that is allowed (%d)" % m)
		"suit":
			expect(h.name_trumps(m), "a suit")
		"play":
			expect(h.play(m), "a card that is allowed (%d)" % m)


func tables() -> void:
	Brain._make_tables()
	for m in [1, 2, 3, 4096, 4097, 8191]:
		expect(Brain._top[m] == int(floor(log(m) / log(2) + 0.0000001)), "the highest of %d" % m)
	var set_ := (1 << 3) | (1 << 9) | (1 << 20)
	expect(Brain._hi(set_, 0) == 9 and Brain._lo(set_, 0) == 3 and Brain._hi(set_, 1) == 20 and Brain._hi(set_, 2) == -1, "highest and lowest of a suit")


## A hand made for a question: the four hands, who leads and the contract.
func _put(hands: Array, contract: int, declarer: int, trumps: int, first: int) -> Object:
	var h = Hand.deal(1, 3)
	h.dealt = hands
	h.turned = hands[3][0]
	h.phase = "play"
	h.contract = contract
	h.declarer = declarer
	h.trumps = trumps
	h.turn = first
	return h


func plain_wins() -> void:
	# Solo with four tricks made by five top trumps: whatever is played, it is made.
	var mine := [0, 1, 13, 14, 26, 27, 28, 29, 47, 48, 49, 50, 51]
	var rest: Array = range(52).filter(func(c: int) -> bool: return not c in mine)
	var h = _put([mine, rest.slice(0, 13), rest.slice(13, 26), rest.slice(26, 39)], Hand.SOLO, 0, 3, 0)
	var b := Brain.new()
	b.begin(Brain.look(h, 0), 30, 4)
	while not b.is_done():
		b.step()
	expect(b.best()[1] == 1.0, "five top trumps are five tricks (%s)" % str(b.best()))
	# A misère hand of twos, threes and fours is made; one of aces is not.
	var low := [0, 1, 2, 13, 14, 15, 26, 27, 28, 39, 40, 41, 3]
	rest = range(52).filter(func(c: int) -> bool: return not c in low)
	var bid = Hand.deal(1, 3)
	bid.dealt = [low, rest.slice(0, 13), rest.slice(13, 26), rest.slice(26, 39)]
	bid.turned = rest[38]
	var said := _think(bid, 0, 40, 2)
	expect(said in [Hand.MISERE, Hand.OPEN], "the lowest cards are a misère (%d)" % said)
	var aces := [12, 11, 10, 9, 8, 25, 24, 23, 38, 37, 51, 50, 49]
	rest = range(52).filter(func(c: int) -> bool: return not c in aces)
	bid.dealt = [aces, rest.slice(0, 13), rest.slice(13, 26), rest.slice(26, 39)]
	said = _think(bid, 0, 40, 2)
	expect(said in [Hand.ABUNDANCE, Hand.DECLARED], "the highest ones are an abundance or more (%d)" % said)
	var nothing := [0, 1, 2, 9, 13, 14, 20, 21, 26, 30, 39, 45, 48]
	rest = range(52).filter(func(c: int) -> bool: return not c in nothing)
	bid.dealt = [nothing, rest.slice(0, 13), rest.slice(13, 26), rest.slice(26, 39)]
	said = _think(bid, 0, 40, 2)
	expect(said in [Hand.PASS, Hand.PROP], "with nothing, nobody plays alone (%d)" % said)


## The unseen cards are swapped between the hands that hold them: nothing a seat can know changes.
func no_peeking() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var compared := 0
	for n in 60:
		var h = Hand.deal(1000 + n, n % 4)
		for _k in rng.randi_range(0, 30):
			if h.phase != "over":
				_move(h, 2, n)
		if h.phase == "over":
			continue
		var seat: int = h.turn
		var was := _think(h, seat, 6, n)
		# Any two others swap all cards nobody has seen.
		var others: Array = [0, 1, 2, 3].filter(func(s: int) -> bool: return s != seat and not h.is_shown(s))
		var a: int = others[0]
		var b: int = others[1]
		var know: Array = h.plays.map(func(p: Array) -> int: return p[1]) + [h.turned]
		var from_a: Array = h.dealt[a].filter(func(c: int) -> bool: return not c in know)
		var from_b: Array = h.dealt[b].filter(func(c: int) -> bool: return not c in know)
		var k := mini(from_a.size(), from_b.size())
		for i in k:
			h.dealt[a].erase(from_a[i])
			h.dealt[b].erase(from_b[i])
			h.dealt[a].append(from_b[i])
			h.dealt[b].append(from_a[i])
		expect(_think(h, seat, 6, n) == was, "other hidden cards, the same choice")
		compared += 1 if k > 0 else 0
	expect(compared > 30, "enough was compared (%d)" % compared)


func imagined() -> void:
	for n in 40:
		var h = Hand.deal(500 + n, n % 4)
		for _k in n:
			if h.phase != "over":
				_move(h, 1, n)
		if h.phase != "play":
			continue
		var b := Brain.new()
		b.begin(Brain.look(h, h.turn), 4, n)
		b._imagine()
		var all := 0
		for s in 4:
			expect(Brain._count(b._h[s]) == h.hand(s).size(), "everybody is dealt as many as he holds")
			expect(all & b._h[s] == 0, "no card twice")
			all |= b._h[s]
		expect(b._h[h.turn] == Brain._bits(h.hand(h.turn)), "my own cards are my own")
		expect(all & Brain._bits(h.plays.map(func(p: Array) -> int: return p[1])) == 0, "nothing that was played")


func whole_hands() -> void:
	var said := {}
	var made := {}
	var thrown := 0
	var from := Time.get_ticks_msec()
	var n := 0
	while n < 260 and Time.get_ticks_msec() - from < 50000:
		var h = Hand.deal(90000 + n, n % 4)
		var guard := 0
		while h.phase != "over" and guard < 90:
			guard += 1
			_move(h, 10, n * 100 + guard)
		expect(h.phase == "over", "the hand ends")
		n += 1
		if h.is_thrown_in():
			thrown += 1
		else:
			said[h.contract] = said.get(h.contract, 0) + 1
			made[h.contract] = made.get(h.contract, 0) + (1 if h.decided() == 1 else 0)
	print("%d hands in %.1f s, %d thrown in; said %s, made %s" % [n, (Time.get_ticks_msec() - from) / 1000.0, thrown, str(said), str(made)])
	expect(n >= 40, "enough hands (%d)" % n)
	expect(thrown < n * 0.35, "most deals are played (%d of %d thrown in)" % [thrown, n])
	var s := 0
	var m := 0
	for k in said:
		s += said[k]
		m += made[k]
	expect(m > s * 0.4 and m < s * 0.85, "contracts are a risk worth taking: %d of %d made" % [m, s])
