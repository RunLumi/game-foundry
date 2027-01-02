extends SceneTree
## The sealed pack: the order comes from the seed and nothing else, is the same everywhere, and the
## fingerprint is what the contract says. Also the two tallies that count what was dealt.

const Rules := preload("res://scripts/rules.gd")
const Deal := preload("res://scripts/deal.gd")
const Tally := preload("res://scripts/tally.gd")

## Worked out outside Godot, by a second implementation (Python hashlib) of the same recipe.
const KNOWN := {
	1: {"pack": [9, 6, 22, 37, 38, 12, 43, 26, 39, 15, 48, 20, 25, 33, 5, 49, 34, 51, 31, 7, 4, 45, 35, 2, 32, 44, 29, 24, 42, 50, 11, 18, 40, 0, 13, 8, 47, 16, 17, 10, 1, 30, 46, 36, 14, 28, 19, 41, 21, 3, 23, 27], "fingerprint": "427835e1"},
	2: {"pack": [19, 10, 30, 48, 43, 36, 18, 35, 6, 3, 40, 26, 22, 24, 11, 27, 33, 46, 14, 0, 20, 50, 42, 8, 12, 31, 49, 39, 17, 4, 37, 21, 44, 34, 13, 41, 29, 47, 28, 45, 38, 16, 51, 15, 32, 5, 23, 9, 25, 7, 1, 2], "fingerprint": "6f930c73"},
}

var _checks := 0
var _failures := 0
var _finished := 0


func _initialize() -> void:
	var tests: Array[Callable] = [_test_permutation, _test_pure, _test_known, _test_spread,
		_test_fingerprint, _test_seed_source, _test_plan, _test_dealing_source, _test_tally]
	for t in tests:
		t.call()
	if _finished != tests.size():
		_fail("only %d of %d test groups ran to the end" % [_finished, tests.size()])
	print("test_deal: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _fail(message: String) -> void:
	_failures += 1
	if _failures <= 40:
		print("FAIL " + message)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_fail(message)


func _is_full_pack(pack: Array) -> bool:
	var sorted := pack.duplicate()
	sorted.sort()
	return sorted == range(52)


func _test_permutation() -> void:
	var seeds: Array = [0, 1, -1, 2, 9223372036854775807, -9223372036854775807, 4294967296]
	for i in 3000:
		seeds.append(i * 7919 + 13)
	var bad := 0
	for s in seeds:
		if not _is_full_pack(Deal.shuffle(s)):
			bad += 1
	_check(bad == 0, "%d shuffles are not a full pack" % bad)
	_finished += 1


func _test_pure() -> void:
	var seen := {}
	for i in 500:
		var a: Array = Deal.shuffle(i)
		var b: Array = Deal.shuffle(i)
		_check(a == b, "seed %d gives two orders" % i)
		seen[str(a)] = true
	_check(seen.size() == 500, "500 seeds gave only %d orders" % seen.size())
	# A caller changing the returned array must not change the next one.
	var first: Array = Deal.shuffle(77)
	var kept := first.duplicate()
	first[0] = -5
	_check(Deal.shuffle(77) == kept, "the shuffle shares an array between calls")
	_finished += 1


func _test_known() -> void:
	# The recipe written out a second time here, over HashingContext instead of String.sha256_buffer.
	for hand_seed in [1, 2, 3, -17, 1234567890123456789]:
		var pack: Array = range(52)
		var words: Array = []
		var counter := 0
		var i := 51
		while i > 0:
			if words.is_empty():
				var h := HashingContext.new()
				h.start(HashingContext.HASH_SHA256)
				h.update(("%d:%d" % [hand_seed, counter]).to_ascii_buffer())
				var digest := h.finish()
				for k in 8:
					words.append(digest[4 * k] * 16777216 + digest[4 * k + 1] * 65536 + digest[4 * k + 2] * 256 + digest[4 * k + 3])
				counter += 1
			var word: int = words.pop_front()
			if word >= 4294967296 - (4294967296 % (i + 1)):
				continue
			var j := word % (i + 1)
			var t = pack[i]
			pack[i] = pack[j]
			pack[j] = t
			i -= 1
		_check(Deal.shuffle(hand_seed) == pack, "seed %d: shuffle differs from the written recipe" % hand_seed)
	for hand_seed in KNOWN:
		var pack: Array = Deal.shuffle(hand_seed)
		_check(pack == KNOWN[hand_seed]["pack"], "seed %d no longer gives the pinned order: %s" % [hand_seed, str(pack)])
		_check(Deal.fingerprint(hand_seed, pack) == KNOWN[hand_seed]["fingerprint"], "seed %d: pinned fingerprint changed" % hand_seed)
	_finished += 1


func _test_spread() -> void:
	# Where the ace of clubs lands, and which card lands on top, over many seeds: chi-square with
	# 51 degrees of freedom. 100 is far out in the tail (the mean is 51).
	const N := 20000
	var lands := PackedInt32Array()
	lands.resize(52)
	var top := PackedInt32Array()
	top.resize(52)
	for s in N:
		var pack: Array = Deal.shuffle(s)
		lands[pack.find(0)] += 1
		top[pack[0]] += 1
	var expected := float(N) / 52.0
	var chi_lands := 0.0
	var chi_top := 0.0
	for i in 52:
		chi_lands += pow(lands[i] - expected, 2) / expected
		chi_top += pow(top[i] - expected, 2) / expected
	print("  spread over %d seeds: chi-square %.1f (position of one card), %.1f (top card), 51 degrees of freedom" % [N, chi_lands, chi_top])
	_check(chi_lands < 100.0, "the ace of clubs does not land evenly: %.1f" % chi_lands)
	_check(chi_top < 100.0, "the top card is not even: %.1f" % chi_top)
	_finished += 1


func _test_fingerprint() -> void:
	for hand_seed in [0, 5, -9, 9223372036854775807]:
		var pack: Array = Deal.shuffle(hand_seed)
		var text := str(hand_seed) + ":"
		for i in 52:
			text += ("," if i > 0 else "") + str(pack[i])
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(text.to_ascii_buffer())
		var want := h.finish().hex_encode().substr(0, 8)
		var got: String = Deal.fingerprint(hand_seed, pack)
		_check(got == want, "fingerprint of seed %d is %s, not %s" % [hand_seed, got, want])
		_check(got.length() == 8 and got.is_valid_hex_number(), "fingerprint is not 8 hex characters: " + got)
		var swapped := pack.duplicate()
		swapped[0] = pack[1]
		swapped[1] = pack[0]
		_check(Deal.fingerprint(hand_seed, swapped) != got, "swapping two cards keeps the fingerprint")
		_check(Deal.fingerprint(hand_seed + (1 if hand_seed < 100 else -1), pack) != got, "another seed keeps the fingerprint")
	_finished += 1


func _test_seed_source() -> void:
	var seen := {}
	for i in 200:
		var s: int = Deal.new_seed()
		_check(s >= 0, "new_seed is negative")
		seen[s] = true
	_check(seen.size() == 200, "new_seed repeats itself")
	var source := FileAccess.get_file_as_string("res://scripts/deal.gd")
	_check(source.contains("generate_random_bytes"), "the seed does not come from the operating system")
	_check(not source.contains("RandomNumberGenerator") and not source.contains("randi"), "deal.gd uses Godot's own generator")
	_finished += 1


func _test_plan() -> void:
	for dealer in 2:
		var plan: Array = Deal.plan(dealer)
		_check(plan.size() == 52, "the plan does not cover the pack")
		var first := []
		for i in 12:
			first.append(plan[i]["to"])
		var nd := 1 - dealer
		_check(first == [nd, nd, -1, -1, dealer, dealer, nd, nd, -1, -1, dealer, dealer], "first deal order is wrong: %s" % str(first))
		for d in range(2, 7):
			var start := 12 + (d - 2) * 8
			var got := []
			for i in range(start, start + 8):
				got.append(plan[i]["to"])
				_check(plan[i]["deal"] == d, "card %d is not in deal %d" % [i, d])
			_check(got == [nd, nd, dealer, dealer, nd, nd, dealer, dealer], "deal %d order is wrong: %s" % [d, str(got)])
		for s in 20:
			var state: Dictionary = Rules.new_hand(s, dealer, {})
			var hands: Array = [[], []]
			var table: Array = []
			for i in 12:
				if plan[i]["to"] < 0:
					table.append(state["pack"][i])
				else:
					hands[plan[i]["to"]].append(state["pack"][i])
			_check(state["pack"] == Deal.shuffle(s), "new_hand does not use the shuffle of its seed")
			_check(state["hands"] == hands and state["table"] == table, "new_hand does not follow the plan (seed %d)" % s)
	_finished += 1


## The dealing path is deal.gd and the two functions of rules.gd that put cards into hands.
func _function_text(source: String, name: String) -> String:
	# From the line that starts the function, not a mention of it in a comment.
	var start := source.find("\nstatic func %s(" % name)
	if start < 0:
		return ""
	var end := source.find("\nstatic func ", start + 10)
	return source.substr(start) if end < 0 else source.substr(start, end - start)


func _test_dealing_source() -> void:
	var rules := FileAccess.get_file_as_string("res://scripts/rules.gd")
	var parts := {
		"deal.gd": FileAccess.get_file_as_string("res://scripts/deal.gd"),
		"Rules.new_hand": _function_text(rules, "new_hand"),
		"Rules._deal_cards": _function_text(rules, "_deal_cards"),
	}
	for name in parts:
		var text: String = parts[name].to_lower()
		_check(text.length() > 100, "%s was not found" % name)
		for word in ["score", "level", "history", "points", "winner", "tally", "match", "telemetry", "time.", "os."]:
			_check(not text.contains(word), "%s mentions '%s'" % [name, word])
	_finished += 1


func _test_tally() -> void:
	var empty: Dictionary = Tally.new_record()
	_check(empty == {"hands": 0, "big": [0, 0], "little": [0, 0], "aces": [0, 0], "sweeps": [0, 0]}, "new record: %s" % str(empty))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var record: Dictionary = Tally.new_record()
	var want := {"hands": 0, "big": [0, 0], "little": [0, 0], "aces": [0, 0], "sweeps": [0, 0]}
	for n in 60:
		var dealer := n % 2
		var state: Dictionary = Rules.new_hand(9000 + n, dealer, {"sweeps": n % 3 != 0})
		_check(Tally.add_hand(record, state) == record, "an unfinished hand was counted")
		while not state["over"]:
			var actions: Array = Rules.legal_actions(state)
			if actions.is_empty():
				_fail("no legal action")
				return
			state = Rules.apply(state, actions[rng.randi() % actions.size()])["state"]
		var plan: Array = Deal.plan(dealer)
		for i in 52:
			var to: int = plan[i]["to"]
			if to < 0:
				continue
			var card: int = state["pack"][i]
			if card == 22:
				want["big"][to] += 1
			if card == 40:
				want["little"][to] += 1
			if card % 13 == 0:
				want["aces"][to] += 1
		for s in 2:
			want["sweeps"][s] += state["sweeps"][s]
		want["hands"] += 1
		var before := record.duplicate(true)
		var after: Dictionary = Tally.add_hand(record, state)
		_check(record == before, "add_hand changed the record it was given")
		record = after
	_check(record == want, "tally %s, expected %s" % [str(record), str(want)])
	# A record that has been through a file with no whole numbers, or that misses a key.
	var loose: Dictionary = Tally.add_hand({"hands": 2.0, "big": [1.0, 0.0]}, Rules.new_hand(1, 0, {}))
	_check(loose["hands"] == 2.0 or loose["hands"] == 2, "a partial record broke")
	var source := FileAccess.get_file_as_string("res://scripts/tally.gd").to_lower()
	_check(not source.contains("fair") and not source.contains("proved"), "the tally claims something")
	_finished += 1
