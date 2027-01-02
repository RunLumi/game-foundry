extends SceneTree
## The sealed pack and the tally. The shuffle is a pure function of the seed (checked against
## orders worked out by a separate SplitMix64 in Python), the dealing path reads nothing but the
## seed and who deals (its source is read here), 200,000 deals give both seats the same luck within
## stated bounds, the pack is never touched during a hand, and "Open the pack" tells where every
## card really went.

const Rules = preload("res://scripts/rules.gd")
const Deal = preload("res://scripts/deal.gd")
const Tally = preload("res://scripts/tally.gd")

## Orders from an independent implementation (Python, unsigned 64-bit arithmetic), 2027-01-02.
const KNOWN := [
	[0, [6, 5, 16, 11, 12, 2, 1, 14, 15, 9, 19, 0, 3, 4, 7, 17, 8, 18, 10, 13]],
	[1, [3, 4, 11, 7, 5, 14, 10, 17, 15, 9, 1, 19, 18, 0, 13, 8, 6, 12, 2, 16]],
	[-1, [10, 16, 6, 15, 1, 18, 19, 12, 5, 8, 9, 13, 3, 17, 2, 14, 0, 4, 11, 7]],
	[66, [18, 14, 10, 1, 11, 7, 8, 13, 3, 2, 5, 16, 9, 0, 15, 12, 19, 6, 4, 17]],
	[9223372036854775807, [2, 18, 9, 1, 19, 4, 11, 12, 6, 0, 14, 15, 16, 8, 7, 13, 10, 17, 3, 5]],
	[-9223372036854775807 - 1, [16, 19, 13, 10, 17, 4, 9, 1, 12, 7, 5, 8, 11, 18, 2, 14, 15, 3, 0, 6]],
	[20270102, [9, 13, 11, 0, 18, 14, 2, 12, 16, 3, 17, 4, 19, 7, 10, 6, 8, 5, 15, 1]],
]
## Fingerprints of those seven packs from the same independent Python (tools/check_pack.py, hashlib), 2027-01-02.
const PRINTS := [
	[0, "ee88f40c"],
	[1, "e605b440"],
	[-1, "50a4bbc4"],
	[66, "43e14767"],
	[9223372036854775807, "b6a0ef24"],
	[-9223372036854775807 - 1, "d2b69f3a"],
	[20270102, "fccd5798"],
]
## Words the dealing path may not contain: the contract's three, and their likely disguises.
const FORBIDDEN := ["score", "level", "history", "bummerl", "match", "tally", "streak", "ahead", "difficult",
	"luck", "bias", "weight", "rig", "static var", "randi", "randf",
	"randomnumbergenerator", "time.", "fileaccess", "engine.", "projectsettings", "os."]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 25:
			print("FAIL: ", what)


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	shuffle()
	fingerprints()
	source()
	layout()
	symmetry()
	pack_in_play()
	tally()
	print("checks=%d failures=%d seconds=%.1f" % [checks, failures, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func shuffle() -> void:
	for pair in KNOWN:
		expect(Deal.shuffle(pair[0]) == pair[1], "shuffle(%d) is the known order" % pair[0])
	var orders := {}
	for seed in 20000:
		var pack: Array = Deal.shuffle(seed - 10000)
		var seen := 0
		for card: int in pack:
			seen |= 1 << card
		if seen != 0xFFFFF or pack.size() != 20:
			expect(false, "shuffle(%d) is not the 20 cards once each" % (seed - 10000))
		orders[str(pack)] = true
	checks += 20000
	expect(orders.size() == 20000, "20,000 neighbouring seeds give 20,000 different orders (%d)" % orders.size())
	expect(Deal.shuffle(12345) == Deal.shuffle(12345), "the same seed gives the same order")
	var seeds := {}
	for i in 64:
		var s: int = Deal.os_seed()
		expect(typeof(s) == TYPE_INT, "os_seed is an int")
		seeds[s] = true
	expect(seeds.size() == 64, "64 seeds from the operating system are all different")


## The fingerprint is a pure function of the seed and the order, in the documented format.
func fingerprints() -> void:
	for pair in PRINTS:
		var pack: Array = Deal.shuffle(pair[0])
		expect(Deal.fingerprint(pair[0], pack) == pair[1], "fingerprint(%d) is the one Python's SHA-256 gives (%s)" % [pair[0], Deal.fingerprint(pair[0], pack)])
	var pack66: Array = Deal.shuffle(66)
	var text := "66:" + ",".join(PackedStringArray(pack66.map(func(c: int) -> String: return str(c))))
	expect(Deal.fingerprint(66, pack66) == text.sha256_text().left(8), "the format is the seed, a colon, the twenty card numbers with commas")
	expect(Deal.fingerprint(66, pack66) == Deal.fingerprint(66, pack66.duplicate()), "the same seed and order give the same fingerprint")
	var swapped := pack66.duplicate()
	swapped[0] = pack66[19]
	swapped[19] = pack66[0]
	expect(Deal.fingerprint(66, swapped) != Deal.fingerprint(66, pack66), "two cards changing places change the fingerprint")
	expect(Deal.fingerprint(67, pack66) != Deal.fingerprint(66, pack66), "another seed changes the fingerprint")
	var marks := {}
	for seed in 5000:
		var m: String = Deal.fingerprint(seed, Deal.shuffle(seed))
		if m.length() != 8 or not m.is_valid_hex_number():
			expect(false, "fingerprint(%d) is not 8 hex characters: %s" % [seed, m])
		marks[m] = true
	checks += 5000
	expect(marks.size() >= 4998, "5,000 packs give (all but) 5,000 different fingerprints (%d)" % marks.size())
	var body := _body(FileAccess.get_file_as_string("res://scripts/deal.gd"), "fingerprint")
	expect(body.begins_with("static func fingerprint(seed: int, pack: Array) -> String:") and not body.contains("Crypto") and not body.contains("shuffle("),
		"fingerprint takes the seed and the order, and nothing else")


func _body(src: String, name: String) -> String:
	var from := src.find("static func %s(" % name)
	if from < 0:
		return ""
	var to := src.find("\nstatic func ", from + 10)
	return src.substr(from, (to if to > 0 else src.length()) - from)


func source() -> void:
	var deal := FileAccess.get_file_as_string("res://scripts/deal.gd")
	var rules := FileAccess.get_file_as_string("res://scripts/rules.gd")
	var new_hand := _body(rules, "new_hand")
	var options := _body(rules, "default_options")
	expect(deal.length() > 800 and new_hand.length() > 300 and options.length() > 40, "the dealing sources were read")
	# os_seed is the one place allowed to reach outside, and only for Crypto's random bytes
	var os_seed := _body(deal, "os_seed")
	expect(os_seed.contains("Crypto.new().generate_random_bytes(8)"), "os_seed takes 8 bytes from the system's random source")
	var path := {"deal.gd": deal.replace(os_seed, ""), "Rules.new_hand": new_hand, "Rules.default_options": options}
	for name: String in path:
		var low: String = path[name].to_lower()
		for word: String in FORBIDDEN:
			expect(not low.contains(word), "%s must not mention \"%s\"" % [name, word])
	expect(_body(deal, "shuffle").begins_with("static func shuffle(seed: int) -> Array:"), "shuffle takes the seed and nothing else")
	expect(_body(deal, "layout").begins_with("static func layout(pack: Array, dealer: int) -> Dictionary:"), "layout takes the pack and the dealer and nothing else")
	expect(not _body(deal, "shuffle").contains("Crypto") and not _body(deal, "layout").contains("Crypto"), "shuffle and layout use no other randomness")
	expect(new_hand.contains("Deal.shuffle(seed)") and new_hand.contains("Deal.layout(pack, dealer)"), "new_hand deals with shuffle(seed) and layout(pack, dealer)")
	expect(new_hand.count("Deal.") == 2 and new_hand.count("pack") <= 6, "new_hand touches the pack only to lay it out")
	expect(not deal.contains("preload(") and not deal.contains("load("), "deal.gd loads no other script")
	# no other engine script changes the pack or shuffles
	for file in ["rules.gd", "seat_view.gd", "tally.gd", "ai.gd", "endgame.gd", "hint.gd"]:
		var src := FileAccess.get_file_as_string("res://scripts/" + file)
		var rest := src.replace(new_hand, "") if file == "rules.gd" else src
		expect(src.length() > 300, "read " + file)
		for line in rest.split("\n"):
			if line.contains("shuffle(") or line.contains("os_seed("):
				expect(line.begins_with("##"), "%s shuffles or draws a seed outside new_hand: %s" % [file, line])
		for bad in ["[\"pack\"] =", "[\"pack\"].", "[\"talon\"] =", "[\"talon\"].shuffle", "[\"talon\"].sort", "[\"talon\"].insert", "[\"talon\"].append", "[\"talon\"].push"]:
			expect(not rest.contains(bad), "%s must not contain %s" % [file, bad])


func layout() -> void:
	var pack: Array = []
	for i in 20:
		pack.append(19 - i)
	for dealer in 2:
		var l: Dictionary = Deal.layout(pack, dealer)
		var first := 1 - dealer
		expect(l["hands"][first] == [pack[0], pack[1], pack[2], pack[7], pack[8]], "non-dealer gets places 1-3 and 8-9")
		expect(l["hands"][dealer] == [pack[3], pack[4], pack[5], pack[9], pack[10]], "dealer gets places 4-6 and 10-11")
		expect(l["trump_card"] == pack[6], "place 7 is the trump card")
		expect(l["talon"] == pack.slice(11), "places 12-20 are the talon in draw order")
	expect(pack[0] == 19 and pack.size() == 20, "layout leaves the pack alone")


func _within(a: int, b: int, what: String) -> void:
	# two counts of the same chance: their difference stays inside 5 * sqrt(a + b) (five standard deviations)
	var bound := 5.0 * sqrt(float(a + b))
	expect(absf(float(a - b)) <= bound, "%s: %d against %d, allowed difference %.0f" % [what, a, b, bound])
	print("  %-44s %7d  %7d   difference %5d, allowed %.0f" % [what, a, b, absi(a - b), bound])


func symmetry() -> void:
	var n: int = int(OS.get_environment("C66_DEALS")) if OS.get_environment("C66_DEALS") != "" else 200000
	var place := []  # place[card][position]
	for card in 20:
		var row := []
		row.resize(20)
		row.fill(0)
		place.append(row)
	# by role (non-dealer, dealer), counted here without tally.gd
	var aces := [0, 0]
	var pairs := [0, 0]
	var royal := [0, 0]
	var points := [0, 0]
	var trump_suits := [0, 0, 0, 0]
	# by seat with the deal alternating, counted by tally.gd
	var t: Dictionary = Tally.empty()
	for i in n:
		var pack: Array = Deal.shuffle(i * 2654435761 + 97)
		for pos in 20:
			place[pack[pos]][pos] += 1
		var trump: int = int(pack[6]) / 5
		trump_suits[trump] += 1
		for role in 2:
			var idx: Array = [0, 1, 2, 7, 8] if role == 0 else [3, 4, 5, 9, 10]
			var has := 0
			for j: int in idx:
				has |= 1 << int(pack[j])
				points[role] += [2, 3, 4, 10, 11][int(pack[j]) % 5]
			if has & (1 << (trump * 5 + 4)) != 0:
				aces[role] += 1
			for s in 4:
				if has & (1 << (s * 5 + 1)) != 0 and has & (1 << (s * 5 + 2)) != 0:
					pairs[role] += 1
					if s == trump:
						royal[role] += 1
		t = Tally.add_hand(t, pack, i % 2)
	print("deals: %d" % n)
	print("  first five cards of                           non-dealer  dealer")
	_within(aces[0], aces[1], "ace of trumps")
	_within(pairs[0], pairs[1], "marriages (king and queen of a suit)")
	_within(royal[0], royal[1], "royal marriages (in trumps)")
	var mean0 := float(points[0]) / n
	var mean1 := float(points[1]) / n
	var mean_bound := 5.0 * 8.2 * sqrt(2.0 / n)
	expect(absf(mean0 - mean1) <= mean_bound, "mean card points %.3f against %.3f, allowed difference %.3f" % [mean0, mean1, mean_bound])
	print("  mean card points                             %8.3f %8.3f   allowed difference %.3f" % [mean0, mean1, mean_bound])
	print("  the same by seat, the deal alternating        seat 0    seat 1   (counted by tally.gd)")
	_within(t["trump_aces"][0], t["trump_aces"][1], "ace of trumps")
	_within(t["marriages"][0], t["marriages"][1], "marriages")
	_within(t["royal_marriages"][0], t["royal_marriages"][1], "royal marriages")
	expect(absf(Tally.mean_points(t, 0) - Tally.mean_points(t, 1)) <= mean_bound, "mean card points by seat")
	expect(t["hands"] == [n, n], "the tally counted every deal for both seats")
	# tally.gd and the count above agree on the totals
	expect(int(t["trump_aces"][0]) + int(t["trump_aces"][1]) == aces[0] + aces[1]
		and int(t["marriages"][0]) + int(t["marriages"][1]) == pairs[0] + pairs[1]
		and int(t["royal_marriages"][0]) + int(t["royal_marriages"][1]) == royal[0] + royal[1]
		and int(t["points"][0]) + int(t["points"][1]) == points[0] + points[1], "tally.gd agrees with the count made here")
	# expected shares: ace of trumps 4/19 of hands... (4/5 that the ace is not the turned card) * 5/19
	var share := float(aces[0] + aces[1]) / (2.0 * n)
	expect(absf(share - 4.0 / 19.0) < 0.004, "a seat holds the ace of trumps in %.4f of deals, expected %.4f" % [share, 4.0 / 19.0])
	# every card in every place equally often: n/20 each, within five standard deviations
	var expected := n / 20.0
	var bound := 5.0 * sqrt(expected * 0.95)
	var worst := 0.0
	for card in 20:
		for pos in 20:
			worst = maxf(worst, absf(place[card][pos] - expected))
	expect(worst <= bound, "card-in-place counts: worst distance from %.0f is %.0f, allowed %.0f" % [expected, worst, bound])
	print("  every card in every place: expected %.0f each, worst distance %.0f, allowed %.0f" % [expected, worst, bound])
	var suit_bound := 5.0 * sqrt(n * 0.25 * 0.75)
	for s in 4:
		expect(absf(trump_suits[s] - n / 4.0) <= suit_bound, "suit %d is trump %d times of %d" % [s, trump_suits[s], n])


func pack_in_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20
	var hands := 3000
	var exchanged := 0
	var stayed := 0
	for h in hands:
		var seed: int = (rng.randi() << 32) ^ rng.randi()
		var dealer := h % 2
		var st: Dictionary = Rules.new_hand(seed, dealer, {})
		var pack: Array = Deal.shuffle(seed)
		var got := {}      # card -> seat that got it from the deal or a draw
		var how := {}
		for seat in 2:
			for card: int in st["hands"][seat]:
				got[card] = seat
				how[card] = "deal"
		var drawn: Array = []
		var swapper := -1
		var turned: int = st["trump_card"]
		var last_taker := -1
		while st["phase"] != "over":
			var legal: Array = Rules.legal_actions(st)
			var a: Dictionary = legal[rng.randi() % legal.size()]
			if a["type"] == "close" and rng.randi() % 8 != 0:
				continue
			var r: Dictionary = Rules.apply(st, a)
			for e: Dictionary in r["events"]:
				if e["type"] == "draw" and e["from"] == "talon":
					drawn.append(int(e["card"]))
					got[int(e["card"])] = int(e["seat"])
					how[int(e["card"])] = "draw"
				elif e["type"] == "draw":
					last_taker = e["seat"]
				elif e["type"] == "exchange":
					swapper = e["seat"]
			st = r["state"]
			if st["pack"] != pack:
				expect(false, "the pack changed during the hand (seed %d)" % seed)
				break
		checks += 1
		expect(drawn == pack.slice(11, 11 + drawn.size()), "talon cards come off in pack order (seed %d)" % seed)
		var rep: Array = Deal.report(st)
		var ok := rep.size() == 20
		for i in 20:
			if not ok:
				break
			var e: Dictionary = rep[i]
			var card: int = pack[i]
			ok = int(e["pos"]) == i + 1 and int(e["card"]) == card
			if i == 6:
				ok = ok and e["dest"] == "trump" and card == turned and bool(e["exchanged"]) == (swapper >= 0)
				if swapper >= 0:
					ok = ok and int(e["seat"]) == swapper and e["how"] == "exchange" and int(e["jack_taken_by"]) == last_taker
				elif last_taker >= 0:
					ok = ok and int(e["seat"]) == last_taker and e["how"] == "last"
				else:
					ok = ok and int(e["seat"]) == -1 and e["how"] == "stayed"
			elif i < 11:
				var want_seat := (1 - dealer) if (i < 3 or i == 7 or i == 8) else dealer
				ok = ok and int(e["seat"]) == want_seat and int(got[card]) == want_seat and e["how"] == "deal" \
					and e["dest"] == ("first3" if i < 6 else "next2")
			elif i - 11 < drawn.size():
				ok = ok and e["dest"] == "talon" and e["how"] == "draw" and int(e["seat"]) == int(got[card])
			else:
				ok = ok and e["dest"] == "talon" and e["how"] == "stayed" and int(e["seat"]) == -1 and not got.has(card)
				stayed += 1
		exchanged += 1 if swapper >= 0 else 0
		expect(ok, "Open the pack is wrong for seed %d: %s" % [seed, str(rep)])
	expect(exchanged > 100 and stayed > 1000, "hands with an exchange (%d) and with cards left in the talon were seen" % exchanged)
	print("pack in play: %d random hands, %d with an exchange; pack untouched, draws in pack order, report right" % [hands, exchanged])


func tally() -> void:
	var t: Dictionary = Tally.empty()
	expect(t == {"v": 1, "hands": [0, 0], "trump_aces": [0, 0], "marriages": [0, 0], "royal_marriages": [0, 0], "points": [0, 0]}, "empty tally")
	expect(Tally.mean_points(t, 0) == 0.0, "no mean before the first hand")
	# places: non-dealer 1-3 and 8-9, dealer 4-6 and 10-11, trump place 7. Suit 2 is trump here.
	var pack := [14, 11, 12, 0, 1, 2, 10, 6, 7, 5, 19, 3, 4, 8, 9, 13, 15, 16, 17, 18]
	var one: Dictionary = Tally.add_hand(t, pack, 1)  # seat 0 is the non-dealer
	expect(one["hands"] == [1, 1] and one["trump_aces"] == [1, 0], "ace of trumps counted for the seat that holds it")
	expect(one["marriages"] == [2, 1] and one["royal_marriages"] == [1, 0], "marriages: two with one royal against one")
	expect(one["points"] == [11 + 3 + 4 + 3 + 4, 2 + 3 + 4 + 2 + 11], "card points of the first five")
	expect(t["hands"] == [0, 0], "add_hand leaves the tally it was given alone")
	var two: Dictionary = Tally.add_hand(one, pack, 0)  # the other seat gets those cards
	expect(two["trump_aces"] == [1, 1] and two["marriages"] == [3, 3] and two["royal_marriages"] == [1, 1] and two["points"] == [47, 47], "the deal the other way round")
	expect(is_equal_approx(Tally.mean_points(two, 0), 23.5), "mean card points")
	expect(Rules.normalize(JSON.parse_string(JSON.stringify(two))) == two, "the tally survives JSON")
	expect(Tally.first_five(pack, 1)[0] == [14, 11, 12, 6, 7], "first five of the non-dealer")
	# the tally shows numbers; it never judges them
	var src := FileAccess.get_file_as_string("res://scripts/tally.gd").to_lower()
	for word in ["fair", "prove", "proof", "guarantee", "honest", "unbiased"]:
		expect(not src.contains(word), "tally.gd must not say \"%s\"" % word)
