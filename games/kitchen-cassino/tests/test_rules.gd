extends SceneTree
## The one rules engine: named positions for every rule of docs/CONTRACT.md, then tens of thousands
## of random hands played to the end beside a referee written here from the rules text, which keeps
## its own copy of the table and piles and shares no code with scripts/rules.gd.

const Rules := preload("res://scripts/rules.gd")
const SeatView := preload("res://scripts/seat_view.gd")

const HANDS := 20000
const BRUTE_POSITIONS := 60

var _checks := 0
var _failures := 0
var _finished := 0
var _seen := {}  # how often each kind of move or ending came up in the random hands


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var tests: Array[Callable] = [_test_cards, _test_new_hand, _test_capture, _test_face_capture,
		_test_new_build, _test_raise, _test_add, _test_one_build_per_value, _test_keeping_the_card,
		_test_trail_and_turns, _test_sweep, _test_dealing_and_end, _test_score, _test_match,
		_test_replay_and_plain_data, _test_selection, _test_explain, _test_seat_view,
		_test_capture_lists, _test_huge_table, _test_random_hands]
	for t in tests:
		t.call()
	if _finished != tests.size():
		_fail("only %d of %d test groups ran to the end" % [_finished, tests.size()])
	print("test_rules: %d checks, %d failures, %.1f s" % [_checks, _failures, (Time.get_ticks_msec() - started) / 1000.0])
	quit(1 if _failures > 0 else 0)


func _fail(message: String) -> void:
	_failures += 1
	if _failures <= 40:
		print("FAIL " + message)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_fail(message)


# ---- building positions ------------------------------------------------------------------------

## "8c" is the eight of clubs, "Td" the ten of diamonds, "As" the ace of spades.
func _c(code: String) -> int:
	return "cdhs".find(code[1]) * 13 + "A23456789TJQK".find(code[0])


func _cs(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(_c(code))
	return out


func _sorted(cards: Array) -> Array:
	var out := cards.duplicate()
	out.sort()
	return out


func _peg(id: int, value: int, cards: String, owner: int, multiple := false) -> Dictionary:
	return {"id": id, "value": value, "cards": _cs(cards), "owner": owner, "multiple": multiple}


## A position with seat 0 to play. The pack behind it is not consistent with it; nothing here deals.
func _pos(mine: String, theirs: String, table: String, builds: Array = []) -> Dictionary:
	var s: Dictionary = Rules.new_hand(1, 1, {})
	s["hands"] = [_cs(mine), _cs(theirs)]
	s["table"] = _cs(table)
	s["builds"] = builds
	s["next_build"] = 100
	return s


func _trail(card: String) -> Dictionary:
	return {"type": "trail", "card": _c(card)}


func _take(card: String, loose: String, builds: Array = []) -> Dictionary:
	return {"type": "capture", "card": _c(card), "loose": _sorted(_cs(loose)), "builds": builds}


func _make(card: String, loose: String, onto: int, value: int) -> Dictionary:
	return {"type": "build", "card": _c(card), "loose": _sorted(_cs(loose)), "onto": onto, "value": value}


func _code(s: Dictionary, action: Dictionary, want: String, what: String) -> void:
	var got: String = Rules.check(s, action)
	_check(got == want, "%s: check said '%s', expected '%s'" % [what, got, want])


func _do(s: Dictionary, action: Dictionary, what: String) -> Dictionary:
	var result: Dictionary = Rules.apply(s, action)
	_check(not result.has("error"), "%s: refused with '%s'" % [what, str(result.get("error", ""))])
	return result


func _kinds(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return e["kind"])


# ---- named positions -----------------------------------------------------------------------------

func _test_cards() -> void:
	_check(Rules.BIG_CASINO == _c("Td") and Rules.LITTLE_CASINO == _c("2s"), "the two casinos")
	for card in 52:
		_check(Rules.suit(card) == card / 13 and Rules.rank(card) == card % 13, "suit and rank of %d" % card)
		var r := card % 13
		_check(Rules.value(card) == (r + 1 if r <= 9 else 0), "value of %d" % card)
		_check(Rules.is_face(card) == (r >= 10), "face of %d" % card)
	_finished += 1


func _test_new_hand() -> void:
	for dealer in 2:
		var s: Dictionary = Rules.new_hand(42, dealer, {})
		for key in ["seed", "dealer", "turn", "deal_no", "pack", "hands", "table", "builds", "taken", "sweeps", "last_capturer", "over", "log", "options"]:
			_check(s.has(key), "state has no " + key)
		_check(s["hands"][0].size() == 4 and s["hands"][1].size() == 4 and s["table"].size() == 4, "4 each and 4 on the table")
		_check(s["turn"] == 1 - dealer and s["dealer"] == dealer and s["seed"] == 42, "the non-dealer leads")
		_check(s["deal_no"] == 1 and not s["over"] and s["last_capturer"] == -1, "a fresh hand")
		_check(s["builds"] == [] and s["taken"] == [[], []] and s["sweeps"] == [0, 0] and s["log"] == [], "nothing taken yet")
		_check(s["options"]["sweeps"] == true and s["options"]["to_11"] == false, "default switches")
	var options := {"to_11": true, "four_colour": true}
	var s2: Dictionary = Rules.new_hand(1, 0, options)
	_check(options == {"to_11": true, "four_colour": true}, "new_hand changed the options it was given")
	_check(s2["options"]["sweeps"] == true and s2["options"]["to_11"] == true and s2["options"]["four_colour"] == true, "options carried")
	_finished += 1


func _test_capture() -> void:
	var s := _pos("8c 9d", "2c 3c", "8d 5c 3d 6c 2d Ks Ah")
	_code(s, _take("8c", "5c 3d"), "", "8 takes 5 + 3")
	_code(s, _take("8c", "8d"), "", "8 takes only the 8")
	_code(s, _take("8c", "8d 5c 3d 6c 2d"), "", "8 takes 8, 5+3 and 6+2 together")
	_code(s, _take("8c", ""), "nothing_taken", "taking nothing is no capture")
	_code(s, _take("8c", "5c 2d"), "sum", "5 + 2 is not 8")
	_code(s, _take("8c", "8d 5c"), "sum", "8 and a stray 5")
	_code(s, _take("8c", "5c 6c 3d 2d Ah"), "sum", "sum 17 cannot be split")
	_code(s, _take("8c", "Ks"), "sum", "a number cannot take a king")
	_code(s, {"type": "capture", "card": _c("8c"), "loose": [_c("8d"), _c("8d")], "builds": []}, "sum", "one card used twice")
	_code(s, _take("8c", "9c"), "sum", "a card that is not on the table")
	_code(s, _take("4c", "8d"), "not_your_card", "a card not in the hand")
	_code(s, _take("8c", "", [5]), "no_such_build", "a build that is not there")
	_code(s, _take("9d", "6c 2d Ah"), "", "9 takes 6 + 2 + A")

	var before := var_to_str(s)
	var result := _do(s, _take("8c", "5c 3d"), "8 takes 5 + 3")
	var n: Dictionary = result["state"]
	_check(var_to_str(s) == before, "apply changed the state it was given")
	_check(n["hands"][0] == _cs("9d") and n["turn"] == 1, "card played, turn passed")
	_check(_sorted(n["taken"][0]) == _sorted(_cs("8c 5c 3d")), "taken pile: %s" % str(n["taken"][0]))
	_check(n["table"] == _cs("8d 6c 2d Ks Ah"), "the rest stays in the order laid")
	_check(n["last_capturer"] == 0 and n["sweeps"] == [0, 0], "last capturer")
	_check(_kinds(result["events"]) == ["played", "captured"], "events: %s" % str(result["events"]))
	var e: Dictionary = result["events"][1]
	_check(e["seat"] == 0 and e["card"] == _c("8c") and _sorted(e["cards"]) == _sorted(_cs("5c 3d")) and e["builds"] == [], "captured event: %s" % str(e))

	var bad: Dictionary = Rules.apply(s, _take("8c", "5c 2d"))
	_check(bad["error"] == "sum" and bad["events"] == [] and bad["state"] == s, "an illegal move changes nothing")
	_check(var_to_str(s) == before, "an illegal move touched the state")

	# A build of the card's value goes with loose cards.
	var b := _pos("8c 2c", "8h", "8d", [_peg(3, 8, "5c 3d", 1)])
	_code(b, _take("8c", "", [3]), "", "8 takes a build of 8")
	_code(b, _take("8c", "8d", [3]), "", "8 takes the build and the loose 8")
	_code(b, _take("8c", "8d"), "", "the opponent's build may be left")
	_code(b, _take("2c", "", [3]), "sum", "a 2 cannot take a build of 8")
	var taken := _do(b, _take("8c", "8d", [3]), "build and loose together")
	_check(taken["state"]["builds"] == [] and _sorted(taken["state"]["taken"][0]) == _sorted(_cs("8c 8d 5c 3d")), "build cards go to the pile")
	_check(taken["events"][1]["builds"] == [3], "captured event names the build")
	_code(_pos("8c", "", "8d"), {"type": "flip", "card": _c("8c")}, "bad_action", "a move that does not exist")
	_code(_pos("8c", "", "8d"), {}, "bad_action", "an empty action")
	_finished += 1


func _test_face_capture() -> void:
	var s := _pos("Kc Qd 5c", "2c", "Kd Kh Qs 5d Js")
	_code(s, _take("Kc", "Kd"), "", "a king takes a king")
	_code(s, _take("Kc", "Kh"), "", "or the other one")
	_code(s, _take("Kc", "Kd Kh"), "face_one_only", "never two")
	_code(s, _take("Kc", "Qs"), "face_one_only", "a king cannot take a queen")
	_code(s, _take("Kc", "Kd 5d"), "face_one_only", "nothing else comes with it")
	_code(s, _take("Kc", ""), "nothing_taken", "nothing")
	_code(s, _take("5c", "Js"), "sum", "a 5 takes no jack")
	var r := _do(s, _take("Qd", "Qs"), "queen takes queen")
	_check(_sorted(r["state"]["taken"][0]) == _sorted(_cs("Qd Qs")), "both queens taken")
	_check(Rules.captures_for(s, _c("Kc")).size() == 2, "one capture for each king on the table")
	_code(s, _make("Kc", "5d", -1, 5), "faces_cannot_build", "a face cannot build")
	_code(_pos("5c 5h", "", "Kd"), _make("5c", "Kd", -1, 5), "faces_cannot_build", "a face cannot be built on")
	_finished += 1


func _test_new_build() -> void:
	var s := _pos("3c 8d 8h 2c", "4c", "5c 8s Ad Jd")
	_code(s, _make("3c", "5c", -1, 8), "", "3 on 5 makes 8")
	_code(s, _make("3c", "5c 8s", -1, 8), "", "3+5 and the loose 8: multiple")
	_code(s, _make("3c", "", -1, 3), "nothing_taken", "a build needs a table card")
	_code(s, _make("3c", "5c", -1, 7), "sum", "3 + 5 is not 7")
	_code(s, _make("2c", "5c", -1, 7), "no_card_to_take_it", "no 7 in the hand")
	_code(s, _make("8d", "8s", -1, 8), "", "8 on 8 with another 8 held")
	_code(s, _make("3c", "8s", -1, 11), "over_ten", "builds stop at ten")
	_code(s, _make("3c", "5c 8s Ad", -1, 8), "sum", "a card left over")
	var r := _do(s, _make("3c", "5c", -1, 8), "build 8")
	var n: Dictionary = r["state"]
	_check(n["builds"].size() == 1, "one build")
	var b: Dictionary = n["builds"][0]
	_check(b["value"] == 8 and b["owner"] == 0 and b["multiple"] == false and _sorted(b["cards"]) == _sorted(_cs("3c 5c")), "the build: %s" % str(b))
	_check(n["table"] == _cs("8s Ad Jd") and n["hands"][0] == _cs("8d 8h 2c") and n["taken"] == [[], []], "cards moved to the build")
	var e: Dictionary = r["events"][1]
	_check(e["kind"] == "built" and e["seat"] == 0 and e["id"] == b["id"] and e["value"] == 8 and e["multiple"] == false, "built event: %s" % str(e))
	var m := _do(s, _make("3c", "5c 8s", -1, 8), "multiple build")
	_check(m["state"]["builds"][0]["multiple"] == true and m["state"]["builds"][0]["value"] == 8, "3+5 | 8 is a multiple build of 8")
	var eights := _do(s, _make("8d", "8s", -1, 8), "two eights")
	_check(eights["state"]["builds"][0]["multiple"] == true, "two groups of 8")
	# Aces: a multiple build of 1 is allowed, a single build is at least 2.
	var aces := _pos("Ac Ad", "", "Ah")
	_code(aces, _make("Ac", "Ah", -1, 1), "", "two aces make a multiple build of 1")
	_code(aces, _make("Ac", "Ah", -1, 2), "no_card_to_take_it", "ace on ace makes 2, with no 2 held")
	var big := _pos("Tc 7d", "", "3h Td")
	_code(big, _make("7d", "3h", -1, 10), "", "7 + 3 build 10")
	_code(big, _make("7d", "3h Td", -1, 10), "", "7+3 and the 10: multiple 10")
	_code(_pos("7c 9d", "", "9h"), _make("7c", "9h", -1, 16), "over_ten", "16 is no value")
	_finished += 1


func _test_raise() -> void:
	# Seat 1 built 5; seat 0 raises it to 7 and takes it over.
	var s := _pos("2c 7d 3c 9c Tc", "5h", "4d 3d 7s", [_peg(1, 5, "4c As", 1)])
	_code(s, _make("2c", "", 1, 7), "", "raise 5 to 7")
	_code(s, _make("2c", "7s", 1, 7), "", "raise and gather the loose 7")
	_code(s, _make("2c", "4d 3d", 1, 7), "", "raise and gather 4 + 3")
	_code(s, _make("2c", "4d", 1, 7), "sum", "4 does not add to 7")
	_code(s, _make("2c", "4d", 1, 11), "over_ten", "11")
	_code(s, _make("2c", "", 1, 8), "sum", "a 2 cannot make 5 into 8")
	_code(s, _make("3c", "", 1, 8), "no_card_to_take_it", "no 8 held")
	_code(s, _make("2c", "", 9, 7), "no_such_build", "no such build")
	_code(_pos("6c Jc", "", "", [_peg(1, 5, "4c As", 1)]), _make("6c", "", 1, 11), "over_ten", "raise past ten")
	var r := _do(s, _make("2c", "", 1, 7), "raise")
	var b: Dictionary = r["state"]["builds"][0]
	_check(b["value"] == 7 and b["owner"] == 0 and b["multiple"] == false and _sorted(b["cards"]) == _sorted(_cs("4c As 2c")), "raised: %s" % str(b))
	var g := _do(s, _make("2c", "4d 3d", 1, 7), "raise and gather")
	b = g["state"]["builds"][0]
	_check(b["value"] == 7 and b["multiple"] == true and b["cards"].size() == 5 and g["state"]["table"] == _cs("7s"), "raised into a multiple: %s" % str(b))
	# Raising your own build, and loose cards alone never change a value.
	var own := _pos("2c 7d", "", "2d", [_peg(1, 5, "4c As", 0)])
	_code(own, _make("2c", "", 1, 7), "", "raise your own build")
	_code(own, _make("2c", "2d", 1, 9), "sum", "loose cards add nothing to the value")
	# A multiple build never changes its value.
	var fixed := _pos("2c 7d", "", "", [_peg(1, 5, "5c 4c As", 1, true)])
	_code(fixed, _make("2c", "", 1, 7), "sum", "a multiple build is fixed")
	_finished += 1


func _test_add() -> void:
	var s := _pos("8c 8d 3c 5c", "9h", "5d 6h 2h", [_peg(4, 8, "6c 2c", 1)])
	_code(s, _make("8c", "", 4, 8), "", "add an 8 to a build of 8")
	_code(s, _make("3c", "5d", 4, 8), "", "add 3 + 5")
	_code(s, _make("3c", "5d 6h 2h", 4, 8), "", "add 3+5 and 6+2")
	_code(s, _make("8c", "6h 2h", 4, 8), "", "add the 8 with 6+2")
	_code(s, _make("3c", "", 4, 8), "sum", "3 alone does not add to 8")
	_code(s, _make("3c", "6h", 4, 8), "sum", "3 + 6 is not 8")
	var r := _do(s, _make("3c", "5d", 4, 8), "add")
	var b: Dictionary = r["state"]["builds"][0]
	_check(b["id"] == 4 and b["value"] == 8 and b["multiple"] == true and b["owner"] == 0 and b["cards"].size() == 4, "added: %s" % str(b))
	_check(r["events"][1] == {"kind": "built", "seat": 0, "id": 4, "value": 8, "multiple": true}, "built event on add: %s" % str(r["events"][1]))
	_code(_pos("3c 2c", "", "5d", [_peg(4, 8, "6c 2c", 1)]), _make("3c", "5d", 4, 8), "no_card_to_take_it", "adding needs an 8 in hand")
	_finished += 1


func _test_one_build_per_value() -> void:
	var s := _pos("3c 8c 2c 6c", "9h", "5d 4d", [_peg(4, 8, "6h 2h", 1)])
	_code(s, _make("3c", "5d", -1, 8), "build_exists", "no second build of 8")
	_code(s, _make("3c", "5d", 4, 8), "", "the cards are added to the build of 8")
	# A build cannot be raised to a value that is already on the table, whoever owns either build.
	for owners in [[1, 1], [0, 1], [1, 0], [0, 0]]:
		var t := _pos("2c 8c 6d", "9h", "3h 5d", [_peg(4, 8, "6h 2h", owners[0]), _peg(5, 6, "4d 2d", owners[1])])
		var kept := var_to_str(t)
		_code(t, _make("2c", "", 5, 8), "build_exists", "raise 6 to 8 beside a build of 8 (owners %s)" % str(owners))
		var refused: Dictionary = Rules.apply(t, _make("2c", "", 5, 8))
		_check(refused.get("error", "") == "build_exists" and refused["events"] == [] and var_to_str(t) == kept, "the refused raise changes nothing: %s" % str(refused.get("error", "")))
		for a in Rules.builds_for(t, _c("2c")) + Rules.legal_actions(t):
			_check(not (a["type"] == "build" and a["onto"] == 5 and a["value"] == 8), "offered: " + str(a))
		_check(Rules.action_for_selection(t, _c("2c"), [], [5]) == [], "the 6 build selected offers no raise")
		_check(Rules.action_for_selection(t, _c("2c"), [], [4, 5]) == [], "both builds selected offer nothing")
		_check(Rules.why_not(t, _c("2c"), [], [5]) == "build_exists", "why not, one selected: " + Rules.why_not(t, _c("2c"), [], [5]))
		_check(Rules.why_not(t, _c("2c"), [], [4, 5]) == "build_exists", "why not, both selected: " + Rules.why_not(t, _c("2c"), [], [4, 5]))
	# Gathering loose cards on the way does not get round it.
	var g := _pos("2c 8c", "9h", "3h 5d", [_peg(4, 8, "6h 2h", 1), _peg(5, 6, "4d 2d", 1)])
	_code(g, _make("2c", "3h 5d", 5, 8), "build_exists", "raise and gather into a taken value")
	# Every list agrees with the referee about this table.
	var listed: Array = Rules.legal_actions(g)
	var brute := _brute(g)
	_check(listed.size() == brute.size(), "with two builds: %d listed, %d by brute force" % [listed.size(), brute.size()])
	# Adding to the build of 8 is as before, and once the 8 is gone the 6 may be raised to 8.
	var add := _pos("2c 8c 6d", "9h", "6s", [_peg(4, 8, "6h 2h", 1), _peg(5, 6, "4d 2d", 1)])
	_code(add, _make("2c", "6s", 4, 8), "", "add 6 + 2 to the build of 8")
	_code(add, _make("8c", "", 4, 8), "no_card_to_take_it", "adding the only 8 is still refused")
	var free := _pos("2c 8c", "9h", "", [_peg(5, 6, "4d 2d", 1)])
	_code(free, _make("2c", "", 5, 8), "", "no build of 8, so the raise stands")
	_check(Rules.action_for_selection(free, _c("2c"), [], [5]) == [_make("2c", "", 5, 8)], "and is offered")
	var raised := _do(free, _make("2c", "", 5, 8), "raise to a free value")
	_check(raised["state"]["builds"].size() == 1 and raised["state"]["builds"][0]["value"] == 8, "one build, now of 8")
	_finished += 1


func _test_keeping_the_card() -> void:
	var s := _pos("8c 3c", "9h", "8d 5d", [_peg(1, 8, "6c 2c", 0)])
	_code(s, _trail("3c"), "owner_cannot_trail", "a builder may not trail")
	_code(s, _trail("8c"), "owner_cannot_trail", "not even the taking card")
	_code(s, _take("8c", "8d"), "keep_your_card", "the only 8 cannot go elsewhere")
	_code(s, _take("8c", "8d", [1]), "", "unless the build goes too")
	_code(s, _take("8c", "", [1]), "", "take the build")
	_code(s, _make("3c", "5d", 1, 8), "", "3 + 5 added while the 8 stays in hand")
	_code(s, _make("8c", "", 1, 8), "no_card_to_take_it", "the last 8 cannot go into the build")
	var two := _pos("8c 8h 3c", "9h", "8d", [_peg(1, 8, "6c 2c", 0)])
	_code(two, _take("8c", "8d"), "", "with two 8s one may go")
	# A second build must not use the card that keeps the first.
	var t := _pos("8c 2c Tc 5c", "9h", "3d 8d", [_peg(1, 8, "6c 2c", 0)])
	_code(t, _make("8c", "2c", -1, 10), "sum", "2c is not on the table")
	var u := _pos("8c 2c Tc", "9h", "2d", [_peg(1, 8, "6c 2h", 0)])
	_code(u, _make("8c", "2d", -1, 10), "keep_your_card", "the only 8 cannot start a build of 10")
	_code(u, _make("2c", "2d", -1, 4), "no_card_to_take_it", "no 4")
	var v := _pos("2c Tc 8c", "9h", "", [_peg(1, 8, "6c 2h", 0)])
	_code(v, _make("2c", "", 1, 10), "", "your own 8 raised to 10 frees the 8")
	# The other side's build puts no duty on you.
	var w := _pos("3c 8c", "8h", "8d", [_peg(1, 8, "6c 2c", 1)])
	_code(w, _trail("3c"), "", "their build, your trail")
	_code(w, _take("8c", "8d"), "", "their build, your 8")
	_finished += 1


func _test_trail_and_turns() -> void:
	var s := _pos("8c 3c", "9h 2h", "8d 5d")
	var r := _do(s, _trail("8c"), "trailing a card that could capture")
	_check(r["state"]["table"] == _cs("8d 5d 8c") and r["state"]["turn"] == 1, "trail goes to the end of the table")
	_check(_kinds(r["events"]) == ["played", "trailed"], "trail events")
	_check(r["state"]["log"] == [_trail("8c")], "log: %s" % str(r["state"]["log"]))
	_code(r["state"], _trail("3c"), "not_your_card", "it is the other side's turn")
	# The log keeps sorted lists whatever order the caller used.
	var t := _pos("8c 3c", "9h", "6d 2d")
	var swapped := {"type": "capture", "card": _c("8c"), "loose": [_c("2d"), _c("6d")], "builds": []}
	swapped["loose"].sort()
	swapped["loose"].reverse()
	var out := _do(t, swapped, "unsorted selection")
	_check(out["state"]["log"][0]["loose"] == _sorted(_cs("6d 2d")), "log entries are sorted")
	_finished += 1


func _test_sweep() -> void:
	var s := _pos("8c 3c", "9h", "5d 3d")
	var r := _do(s, _take("8c", "5d 3d"), "sweep")
	_check(r["state"]["sweeps"] == [1, 0] and _kinds(r["events"]) == ["played", "captured", "sweep"], "a sweep: %s" % str(r["events"]))
	_check(r["events"][2]["seat"] == 0, "sweep seat")
	var with_build := _pos("8c 3c", "9h", "8d", [_peg(1, 9, "6c 3d", 1)])
	var left := _do(with_build, _take("8c", "8d"), "build left behind")
	_check(left["state"]["sweeps"] == [0, 0], "a build left is no sweep")
	var build_only := _pos("9c 3c", "9h", "", [_peg(1, 9, "6c 3d", 1)])
	var all := _do(build_only, _take("9c", "", [1]), "sweep of a build")
	_check(all["state"]["sweeps"] == [1, 0], "taking the only build sweeps")
	var off := _pos("8c 3c", "9h", "8d")
	off["options"]["sweeps"] = false
	var counted := _do(off, _take("8c", "8d"), "sweep with the switch off")
	var lines: Array = Rules.score(counted["state"])["lines"]
	_check(lines.filter(func(l: Dictionary) -> bool: return l["key"] == "sweep").is_empty(), "no sweep points with the switch off")
	var on_lines: Array = Rules.score(r["state"])["lines"].filter(func(l: Dictionary) -> bool: return l["key"] == "sweep")
	_check(on_lines.size() == 1 and on_lines[0]["seat"] == 0 and on_lines[0]["points"] == 1 and _sorted(on_lines[0]["cards"]) == _sorted(_cs("8c 5d 3d")), "sweep line names its cards: %s" % str(on_lines))
	_finished += 1


func _test_dealing_and_end() -> void:
	# Both hands run out: four more each, none to the table.
	var s: Dictionary = Rules.new_hand(3, 0, {})
	var events: Array = []
	var deals := 1
	while not s["over"]:
		var actions: Array = Rules.legal_actions(s)
		var pick: Dictionary = actions[actions.size() - 1]  # the last is a trail or a small move
		var table_before: Array = s["table"].duplicate()
		var result := _do(s, pick, "playing through")
		s = result["state"]
		events = result["events"]
		for e in events:
			if e["kind"] == "dealt":
				deals += 1
				_check(e["deal_no"] == deals and e["last"] == (deals == 6), "dealt event: %s" % str(e))
				_check(s["hands"][0].size() == 4 and s["hands"][1].size() == 4, "four more each")
				_check(s["turn"] == 1, "the non-dealer leads each deal")
				_check(s["table"].size() <= table_before.size() + 1, "no cards dealt to the table")
		if deals > 6:
			break
	_check(deals == 6 and s["log"].size() == 48 and s["over"] and s["next_card"] == 52, "six deals, 48 cards played")
	_check(events[events.size() - 1]["kind"] == "over", "the last event is over")
	_code(s, _trail("3c"), "game_over", "nothing after the end")
	_check(Rules.legal_actions(s) == [], "no moves when over")

	# Cards left on the table go to whoever captured last, and that is no sweep.
	var t := _pos("3c", "", "Kd 5d")
	t["next_card"] = 52
	t["deal_no"] = 6
	t["last_capturer"] = 1
	var r := _do(t, _trail("3c"), "the last card")
	_check(r["state"]["over"] and r["state"]["table"] == [] and r["state"]["sweeps"] == [0, 0], "table cleared, no sweep")
	_check(_sorted(r["state"]["taken"][1]) == _sorted(_cs("Kd 5d 3c")), "residue to the last capturer")
	_check(_kinds(r["events"]) == ["played", "trailed", "residue", "over"], "end events: %s" % str(r["events"]))
	_check(r["events"][2]["seat"] == 1 and _sorted(r["events"][2]["cards"]) == _sorted(_cs("Kd 5d 3c")), "residue event")
	# The last capture of a hand is a sweep if the capture itself empties the table.
	var u := _pos("5c", "", "5d")
	u["next_card"] = 52
	u["deal_no"] = 6
	var swept := _do(u, _take("5c", "5d"), "last capture")
	_check(swept["state"]["over"] and swept["state"]["sweeps"] == [1, 0], "the last capture can sweep")
	_check(_kinds(swept["events"]) == ["played", "captured", "sweep", "over"], "no residue when nothing is left: %s" % str(swept["events"]))
	_finished += 1


func _score_of(taken0: Array, taken1: Array, sweeps: Array, sweeps_on := true) -> Dictionary:
	var s: Dictionary = Rules.new_hand(1, 0, {"sweeps": sweeps_on})
	s["taken"] = [taken0, taken1]
	s["sweeps"] = sweeps
	s["sweep_cards"] = []
	for seat in 2:
		for n in sweeps[seat]:
			s["sweep_cards"].append({"seat": seat, "cards": []})
	s["over"] = true
	return Rules.score(s)


func _line(score: Dictionary, key: String) -> Dictionary:
	for l in score["lines"]:
		if l["key"] == key:
			return l
	return {}


func _test_score() -> void:
	var all: Array = range(52)
	var everything := _score_of(all, [], [0, 0])
	_check(everything["total"] == [11, 0], "3 + 1 + 2 + 1 + 4 = 11, got %s" % str(everything["total"]))
	_check(everything["lines"].filter(func(l: Dictionary) -> bool: return l["key"] == "ace").size() == 4, "one line per ace")
	var clubs_and_diamonds: Array = range(26)
	var rest: Array = range(26, 52)
	var split := _score_of(clubs_and_diamonds, rest, [2, 1])
	var cards := _line(split, "cards")
	_check(cards["seat"] == -1 and cards["points"] == 0 and cards["count"] == [26, 26], "26 each scores nobody: %s" % str(cards))
	var spades := _line(split, "spades")
	_check(spades["seat"] == 1 and spades["points"] == 1 and spades["count"] == [0, 13] and spades["cards"].size() == 13, "spades: %s" % str(spades))
	_check(_line(split, "big")["seat"] == 0 and _line(split, "big")["points"] == 2 and _line(split, "big")["cards"] == [Rules.BIG_CASINO], "10 of diamonds")
	_check(_line(split, "little")["seat"] == 1 and _line(split, "little")["points"] == 1 and _line(split, "little")["cards"] == [Rules.LITTLE_CASINO], "2 of spades")
	_check(split["total"] == [2 + 2 + 2, 1 + 1 + 2 + 1], "split totals: %s" % str(split["total"]))
	var tie_spades := _score_of(_cs("2s 3s"), _cs("4s 5s"), [0, 0])
	_check(_line(tie_spades, "spades")["seat"] == -1 and _line(tie_spades, "spades")["points"] == 0, "a tie for spades scores nobody")
	var off := _score_of(all, [], [3, 2], false)
	_check(off["total"] == [11, 0], "sweeps do not count when off")
	var on := _score_of(all, [], [3, 2])
	_check(on["total"] == [14, 2], "sweeps count when on: %s" % str(on["total"]))
	_finished += 1


func _test_match() -> void:
	var m: Dictionary = Rules.match_new({})
	_check(m["points"] == [0, 0] and m["hands"] == 0 and m["winner"] == -1, "a new game: %s" % str(m))
	var before := m.duplicate(true)
	var m1: Dictionary = Rules.match_apply(m, {"total": [10, 8]})
	_check(m == before, "match_apply changed its argument")
	_check(m1["points"] == [10, 8] and m1["hands"] == 1 and m1["winner"] == -1, "running score")
	var m2: Dictionary = Rules.match_apply(m1, {"total": [10, 2]})
	_check(m2["winner"] == -1, "20 is not 21")
	_check(Rules.match_apply(m2, {"total": [1, 2]})["winner"] == 0, "21 wins")
	_check(Rules.match_apply(m2, {"total": [1, 13]})["winner"] == 1, "both reach 21: the higher wins")
	var level: Dictionary = Rules.match_apply(m2, {"total": [2, 12]})
	_check(level["points"] == [22, 22] and level["winner"] == -1, "equal: another hand")
	_check(Rules.match_apply(level, {"total": [0, 1]})["winner"] == 1, "and the next hand decides")
	var short: Dictionary = Rules.match_new({"to_11": true})
	_check(Rules.target(short["options"]) == 11 and Rules.target({}) == 21, "targets")
	_check(Rules.match_apply(short, {"total": [11, 0]})["winner"] == 0, "to 11")
	# A game that has been through a JSON file holds floats.
	var read_back: Dictionary = JSON.parse_string(JSON.stringify(m1))
	var on: Dictionary = Rules.match_apply(read_back, {"total": [11, 0]})
	_check(on["points"] == [21, 8] and typeof(on["points"][0]) == TYPE_INT and on["winner"] == 0 and on["hands"] == 2, "a game read back: %s" % str(on))
	_finished += 1


func _test_replay_and_plain_data() -> void:
	var s: Dictionary = Rules.new_hand(-991, 1, {"to_11": true})
	for i in 20:
		var actions: Array = Rules.legal_actions(s)
		s = Rules.apply(s, actions[(i * 7) % actions.size()])["state"]
	var log: Array = s["log"].duplicate(true)
	var again: Dictionary = Rules.replay(-991, 1, {"to_11": true}, log)
	_check(again["error"] == "" and again["state"] == s, "replay gives another state")
	_check(log == s["log"], "replay changed the log")
	var text := var_to_str(s)
	_check(str_to_var(text) == s, "the state does not survive var_to_str")
	_check(not text.contains("Object") and not text.contains("Resource"), "the state holds objects")
	var reloaded: Dictionary = str_to_var(text)
	_check(Rules.legal_actions(reloaded) == Rules.legal_actions(s), "a reloaded state plays differently")
	var bad: Array = log.duplicate(true)
	bad[10] = {"type": "trail", "card": bad[3]["card"]}
	var refused: Dictionary = Rules.replay(-991, 1, {"to_11": true}, bad)
	_check(refused["error"] != "" and refused["state"] == {}, "a log with an illegal action is accepted")
	_check(Rules.replay(-991, 1, {}, [{"type": "nonsense"}])["error"] != "", "nonsense in the log")
	_check(Rules.replay(-991, 1, {}, ["x"])["error"] != "", "a string in the log")
	_check(Rules.replay(-991, 1, {}, [])["state"] == Rules.new_hand(-991, 1, {}), "an empty log is a fresh hand")
	_finished += 1


func _test_selection() -> void:
	var s := _pos("8c 3c 8d", "9h", "5d 3d 8s Kd", [_peg(1, 5, "4c As", 1)])
	var none: Array = Rules.action_for_selection(s, _c("3c"), [], [])
	_check(none == [_trail("3c")], "nothing selected is the trail: %s" % str(none))
	var take: Array = Rules.action_for_selection(s, _c("8c"), _cs("5d 3d"), [])
	_check(take.size() == 2 and take.has(_take("8c", "5d 3d")) and take.has(_make("8c", "5d 3d", -1, 8)), "8 with 5 and 3: take them, or keep the other 8 and build: %s" % str(take))
	var both: Array = Rules.action_for_selection(s, _c("8c"), _cs("8s"), [])
	_check(both.has(_take("8c", "8s")) and both.has(_make("8c", "8s", -1, 8)) and both.size() == 2, "8 on 8: take it or build 8: %s" % str(both))
	var raise: Array = Rules.action_for_selection(s, _c("3c"), [], [1])
	_check(raise == [_make("3c", "", 1, 8)], "3 on the build of 5: %s" % str(raise))
	var add: Array = Rules.action_for_selection(s, _c("3c"), _cs("5d"), [])
	_check(add == [_make("3c", "5d", -1, 8)], "3 on 5: build 8: %s" % str(add))
	_check(Rules.action_for_selection(s, _c("3c"), _cs("Kd"), []) == [], "a king in a build")
	_check(Rules.why_not(s, _c("3c"), _cs("Kd"), []) == "faces_cannot_build", "why not the king: %s" % Rules.why_not(s, _c("3c"), _cs("Kd"), []))
	var lacking := _pos("3c 2c", "", "5d")
	_check(Rules.why_not(lacking, _c("3c"), _cs("5d"), []) == "no_card_to_take_it", "no 8 held: %s" % Rules.why_not(lacking, _c("3c"), _cs("5d"), []))
	var owner := _pos("3c 8c", "", "2d", [_peg(1, 8, "6c 2c", 0)])
	_check(Rules.why_not(owner, _c("3c"), [], []) == "owner_cannot_trail", "why no trail")
	_check(Rules.why_not(owner, _c("8c"), [], [1]) == "", "something can be done")
	_check(Rules.why_not(s, _c("4h"), [], []) == "not_your_card", "not in hand")
	_check(Rules.why_not(s, _c("8c"), _cs("5d"), []) == "sum", "5 with an 8 does nothing: %s" % Rules.why_not(s, _c("8c"), _cs("5d"), []))
	_check(Rules.why_not(_pos("6c Jc", "", "", [_peg(1, 5, "4c As", 1)]), _c("6c"), [], [1]) == "over_ten", "why no raise past ten")
	var exists := _pos("3c 8c", "", "5d", [_peg(1, 8, "6c 2c", 1)])
	_check(Rules.why_not(exists, _c("3c"), _cs("5d"), []) == "build_exists", "why no second build: %s" % Rules.why_not(exists, _c("3c"), _cs("5d"), []))
	_check(Rules.action_for_selection(exists, _c("3c"), _cs("5d"), [1]) == [_make("3c", "5d", 1, 8)], "select the build to add to it")
	var t := _pos("2c 8c", "9h", "", [_peg(4, 8, "6h 2h", 1), _peg(5, 6, "4d 2d", 1)])
	_check(Rules.action_for_selection(t, _c("8c"), [], [4]).has(_take("8c", "", [4])), "take the 8")
	_finished += 1


func _test_explain() -> void:
	var s := _pos("8c 3c 2c Kc", "9h", "5d 3d 8s Kd", [_peg(1, 5, "4c As", 1)])
	var e: Dictionary = Rules.explain(s, _take("8c", "5d 3d 8s"))
	_check(e["kind"] == "take" and e["value"] == 8 and e["builds"] == [], "take: %s" % str(e))
	var groups: Array = e["groups"].map(func(g: Array) -> Array: return _sorted(g))
	_check(groups.size() == 2 and groups.has(_sorted(_cs("5d 3d"))) and groups.has(_cs("8s")), "8 takes 8 and 5 + 3: %s" % str(e["groups"]))
	var face: Dictionary = Rules.explain(s, _take("Kc", "Kd"))
	_check(face["kind"] == "face" and face["groups"] == [_cs("Kd")], "face: %s" % str(face))
	var raise: Dictionary = Rules.explain(s, _make("3c", "", 1, 8))
	_check(raise["kind"] == "raise" and raise["value"] == 8 and raise["builds"] == [1] and _sorted(raise["groups"][0]) == _sorted(_cs("4c As 3c")), "raise: %s" % str(raise))
	var build: Dictionary = Rules.explain(s, _make("3c", "5d 8s", -1, 8))
	_check(build["kind"] == "build" and build["value"] == 8 and build["groups"].size() == 2 and build["groups"][0][0] == _c("3c"), "build: %s" % str(build))
	var add_state := _pos("3c 8c", "9h", "5d", [_peg(1, 8, "6c 2c", 1)])
	var add: Dictionary = Rules.explain(add_state, _make("3c", "5d", 1, 8))
	_check(add["kind"] == "add" and add["builds"] == [1] and add["groups"] == [_cs("3c 5d")], "add: %s" % str(add))
	var trail: Dictionary = Rules.explain(s, _trail("2c"))
	_check(trail["kind"] == "trail" and trail["value"] == 2 and trail["groups"] == [], "trail: %s" % str(trail))
	_finished += 1


func _test_seat_view() -> void:
	var s: Dictionary = Rules.new_hand(12, 0, {})
	for i in 11:
		var actions: Array = Rules.legal_actions(s)
		s = Rules.apply(s, actions[i % actions.size()])["state"]
	for seat in 2:
		var view: Dictionary = SeatView.of(s, seat)
		for key in ["seat", "hand", "table", "builds", "taken", "sweeps", "other_count", "pack_left", "dealer", "turn", "deal_no", "options", "unseen"]:
			_check(view.has(key), "view has no " + key)
		for key in ["seed", "pack", "hands", "log", "next_card", "sweep_cards"]:
			_check(not view.has(key), "view shows " + key)
		var unseen: Array = s["pack"].slice(int(s["next_card"]))
		unseen.append_array(s["hands"][1 - seat])
		unseen.sort()
		_check(view["unseen"] == unseen, "unseen is not pack remainder plus other hand")
		_check(view["other_count"] == s["hands"][1 - seat].size() and view["pack_left"] == 52 - s["next_card"], "counts")
		_check(view["hand"] == s["hands"][seat] and view["table"] == s["table"] and view["taken"] == s["taken"], "the open cards")
		var copy := var_to_str(s)
		view["hand"].clear()
		view["table"].append(99)
		view["taken"][0].append(99)
		if not view["builds"].is_empty():
			view["builds"][0]["cards"].append(99)
		view["options"]["sweeps"] = false
		_check(var_to_str(s) == copy, "changing a view changes the state")
	_finished += 1


# ---- the referee ----------------------------------------------------------------------------------

func _ref_value(card: int) -> int:
	var r := card % 13
	return 0 if r > 9 else r + 1


func _ref_has_value(cards: Array, v: int) -> bool:
	for card in cards:
		if _ref_value(card) == v:
			return true
	return false


## Can these cards be dealt into groups that each add to v? Walks every subset: a subset is reachable
## when its cards can be laid down one at a time without any group running past v.
func _ref_splits(cards: Array, v: int) -> bool:
	var n := cards.size()
	var total := 0
	for card in cards:
		var x := _ref_value(card)
		if x == 0 or x > v:
			return false
		total += x
	if total % v != 0:
		return false
	if n == 0 or total == v:
		return true
	var sums := PackedInt32Array()
	sums.resize(1 << n)
	sums.fill(-1)
	sums[0] = 0
	for mask in (1 << n):
		var at := sums[mask]
		if at < 0:
			continue
		var room := v - (at % v)
		for i in n:
			if mask & (1 << i) == 0 and _ref_value(cards[i]) <= room:
				sums[mask | (1 << i)] = at + _ref_value(cards[i])
	return sums[(1 << n) - 1] == total


func _ref_distinct_in(cards: Array, pool: Array) -> bool:
	for i in cards.size():
		if not pool.has(cards[i]) or cards.find(cards[i]) != i:
			return false
	return true


func _ref_find(builds: Array, id: int) -> Dictionary:
	for b in builds:
		if b["id"] == id:
			return b
	return {}


func _ref_value_build(builds: Array, v: int) -> Dictionary:
	for b in builds:
		if b["value"] == v:
			return b
	return {}


func _ref_legal(hand: Array, table: Array, builds: Array, seat: int, action: Dictionary) -> bool:
	var card: int = action["card"]
	if not hand.has(card):
		return false
	var rest := hand.duplicate()
	rest.erase(card)
	if action["type"] == "trail":
		return builds.filter(func(b: Dictionary) -> bool: return b["owner"] == seat).is_empty()
	var loose: Array = action["loose"]
	if not _ref_distinct_in(loose, table):
		return false
	var gone := {}  # builds this move removes or rewrites: their old duty ends
	if action["type"] == "capture":
		var ids: Array = action["builds"]
		for i in ids.size():
			if _ref_find(builds, ids[i]).is_empty() or ids.find(ids[i]) != i:
				return false
		if card % 13 > 9:
			if not ids.is_empty() or loose.size() != 1 or loose[0] % 13 != card % 13:
				return false
		else:
			var v := _ref_value(card)
			if loose.is_empty() and ids.is_empty():
				return false
			for id in ids:
				if _ref_find(builds, id)["value"] != v:
					return false
			if not _ref_splits(loose, v):
				return false
		for id in ids:
			gone[id] = true
	else:
		var v: int = action["value"]
		var onto: int = action["onto"]
		if card % 13 > 9 or v < 1 or v > 10 or not _ref_has_value(rest, v):
			return false
		var group := [card]
		group.append_array(loose)
		if onto == -1:
			if loose.is_empty() or not _ref_value_build(builds, v).is_empty() or not _ref_splits(group, v):
				return false
		else:
			var b := _ref_find(builds, onto)
			if b.is_empty():
				return false
			if v == b["value"]:
				if not _ref_splits(group, v):
					return false
			else:
				if b["multiple"] or b["value"] + _ref_value(card) != v or not _ref_splits(loose, v):
					return false
				# No raising to a value that is already on the table.
				if not _ref_value_build(builds, v).is_empty():
					return false
			gone[onto] = true
	for b in builds:
		if b["owner"] == seat and not gone.has(b["id"]) and not _ref_has_value(rest, b["value"]):
			return false
	return true


func _ref_new(state: Dictionary) -> Dictionary:
	var ref := {"hands": [[], []], "table": [], "builds": [], "piles": [[], []], "sweeps": [0, 0], "last": -1, "next_id": 1000, "deal": 0, "turn": 1 - int(state["dealer"]), "plies": 0}
	_ref_deal(ref, state["pack"], state["dealer"])
	return ref


func _ref_deal(ref: Dictionary, pack: Array, dealer: int) -> void:
	var nd := 1 - dealer
	ref["deal"] += 1
	if ref["deal"] == 1:
		ref["hands"][nd] = [pack[0], pack[1], pack[6], pack[7]]
		ref["hands"][dealer] = [pack[4], pack[5], pack[10], pack[11]]
		ref["table"] = [pack[2], pack[3], pack[8], pack[9]]
	else:
		var at: int = 12 + (ref["deal"] - 2) * 8
		ref["hands"][nd] = [pack[at], pack[at + 1], pack[at + 4], pack[at + 5]]
		ref["hands"][dealer] = [pack[at + 2], pack[at + 3], pack[at + 6], pack[at + 7]]


func _ref_apply(ref: Dictionary, state: Dictionary, action: Dictionary) -> void:
	var seat: int = ref["turn"]
	var card: int = action["card"]
	ref["hands"][seat].erase(card)
	var builds: Array = ref["builds"]
	match action["type"]:
		"trail":
			ref["table"].append(card)
		"capture":
			var pile: Array = ref["piles"][seat]
			pile.append(card)
			for x in action["loose"]:
				ref["table"].erase(x)
				pile.append(x)
			for id in action["builds"]:
				# The referee numbers builds its own way, so the engine's id is turned into a value.
				var b := _ref_value_build(builds, _ref_find(state["builds"], id)["value"])
				pile.append_array(b["cards"])
				builds.erase(b)
			ref["last"] = seat
			if ref["table"].is_empty() and builds.is_empty():
				ref["sweeps"][seat] += 1
				_seen["sweep"] = _seen.get("sweep", 0) + 1
			if card % 13 > 9:
				_seen["face capture"] = _seen.get("face capture", 0) + 1
			if not action["builds"].is_empty():
				_seen["build taken"] = _seen.get("build taken", 0) + 1
		"build":
			var v: int = action["value"]
			var added := [card]
			for x in action["loose"]:
				ref["table"].erase(x)
				added.append(x)
			if action["onto"] == -1:
				ref["builds"].append({"id": ref["next_id"], "value": v, "cards": added, "owner": seat, "multiple": false})
				ref["next_id"] += 1
				_seen["new build"] = _seen.get("new build", 0) + 1
			else:
				var b := _ref_value_build(builds, _ref_find(state["builds"], action["onto"])["value"])
				if b["value"] == v:
					b["multiple"] = true
					_seen["added to a build"] = _seen.get("added to a build", 0) + 1
				else:
					_seen["raised"] = _seen.get("raised", 0) + 1
					if not _ref_value_build(builds, v).is_empty():
						_fail("a build was raised to a value already on the table")
				b["cards"].append_array(added)
				b["value"] = v
				b["owner"] = seat
			var made := _ref_value_build(builds, v)
			var sum := 0
			for x in made["cards"]:
				sum += _ref_value(x)
			if sum > v:
				made["multiple"] = true
				_seen["multiple build"] = _seen.get("multiple build", 0) + 1
	ref["plies"] += 1
	ref["turn"] = 1 - seat
	if ref["hands"][0].is_empty() and ref["hands"][1].is_empty():
		if ref["deal"] < 6:
			_ref_deal(ref, state["pack"], state["dealer"])
		else:
			var left: Array = ref["table"].duplicate()
			for b in builds:
				left.append_array(b["cards"])
				_fail("a build outlived the hand")
			if ref["last"] >= 0 and not left.is_empty():
				ref["piles"][ref["last"]].append_array(left)
				ref["table"] = []
				_seen["residue"] = _seen.get("residue", 0) + 1


## Every raise in this position that would make a second build of one value must be refused and unlisted.
func _ref_refused_raises(s: Dictionary) -> String:
	if s["over"] or s["builds"].size() < 2:
		return ""
	for card in s["hands"][s["turn"]]:
		for low in s["builds"]:
			for high in s["builds"]:
				if low["multiple"] or low["value"] + _ref_value(card) != high["value"] or _ref_value(card) == 0:
					continue
				var action := {"type": "build", "card": card, "loose": [], "onto": low["id"], "value": high["value"]}
				_seen["raise onto a taken value refused"] = _seen.get("raise onto a taken value refused", 0) + 1
				if Rules.check(s, action) != "build_exists":
					return "raise to a taken value says '%s'" % Rules.check(s, action)
				for listed in Rules.builds_for(s, card):
					if listed["onto"] == low["id"] and listed["value"] == high["value"]:
						return "builds_for offers a raise to a taken value"
	return ""


## Everything the engine's state must say after a move, against the referee. Returns "" or a reason.
func _ref_compare(ref: Dictionary, s: Dictionary) -> String:
	var mask := 0
	var count := 0
	var groups: Array = [s["hands"][0], s["hands"][1], s["table"], s["taken"][0], s["taken"][1], s["pack"].slice(s["next_card"])]
	for b in s["builds"]:
		groups.append(b["cards"])
	for group in groups:
		for card in group:
			mask |= 1 << card
			count += 1
	if count != 52 or mask != (1 << 52) - 1:
		return "the 52 cards are not all accounted for (%d)" % count
	for seat in 2:
		if _sorted(s["hands"][seat]) != _sorted(ref["hands"][seat]):
			return "hand %d differs" % seat
		if s["taken"][seat].size() != ref["piles"][seat].size() or _sorted(s["taken"][seat]) != _sorted(ref["piles"][seat]):
			return "pile %d differs" % seat
	if s["table"] != ref["table"]:
		return "table differs"
	if s["sweeps"] != ref["sweeps"] or s["last_capturer"] != ref["last"]:
		return "sweeps or last capturer differ"
	if not s["over"] and (s["turn"] != ref["turn"] or s["deal_no"] != ref["deal"]):
		return "turn or deal differs"
	if s["builds"].size() != ref["builds"].size():
		return "number of builds differs"
	var values := {}
	for b in s["builds"]:
		if values.has(b["value"]):
			return "two builds of %d" % b["value"]
		values[b["value"]] = true
		var r := _ref_value_build(ref["builds"], b["value"])
		if r.is_empty() or r["owner"] != b["owner"] or r["multiple"] != b["multiple"] or _sorted(r["cards"]) != _sorted(b["cards"]):
			return "build of %d differs: %s / %s" % [b["value"], str(b), str(r)]
		if not _ref_has_value(s["hands"][b["owner"]], b["value"]):
			return "the owner of the %d build holds no %d" % [b["value"], b["value"]]
		var sum := 0
		for card in b["cards"]:
			sum += _ref_value(card)
		if not _ref_splits(b["cards"], b["value"]) or b["multiple"] != (sum > b["value"]) or b["value"] > 10:
			return "build does not add up: %s" % str(b)
	return ""


func _ref_totals(ref: Dictionary, sweeps_on: bool) -> Array:
	var out := [0, 0]
	var spades := [0, 0]
	for seat in 2:
		for card in ref["piles"][seat]:
			if card >= 39:
				spades[seat] += 1
			if card % 13 == 0:
				out[seat] += 1
			if card == 22:
				out[seat] += 2
			if card == 40:
				out[seat] += 1
		if sweeps_on:
			out[seat] += ref["sweeps"][seat]
	for seat in 2:
		if ref["piles"][seat].size() > ref["piles"][1 - seat].size():
			out[seat] += 3
		if spades[seat] > spades[1 - seat]:
			out[seat] += 1
	return out


# ---- every subset: the lists against brute force ---------------------------------------------------

func _key(a: Dictionary) -> String:
	return str([a["type"], a["card"], a.get("loose", []), a.get("builds", []), a.get("onto", -2), a.get("value", 0)])


func _subsets(items: Array) -> Array:
	var out: Array = []
	for mask in (1 << items.size()):
		var pick: Array = []
		for i in items.size():
			if mask & (1 << i):
				pick.append(items[i])
		pick.sort()
		out.append(pick)
	return out


func _brute(s: Dictionary) -> Array:
	var seat: int = s["turn"]
	var hand: Array = s["hands"][seat]
	var loose_sets := _subsets(s["table"])
	var ids: Array = s["builds"].map(func(b: Dictionary) -> int: return b["id"])
	var build_sets := _subsets(ids)
	var disagreements := 0
	var legal: Array = []
	for card in hand:
		var candidates: Array = [{"type": "trail", "card": card}]
		for loose in loose_sets:
			for picked in build_sets:
				candidates.append({"type": "capture", "card": card, "loose": loose, "builds": picked})
			for onto in [-1] + ids:
				for v in range(1, 12):
					candidates.append({"type": "build", "card": card, "loose": loose, "onto": onto, "value": v})
		for action in candidates:
			var ref_ok := _ref_legal(hand, s["table"], s["builds"], seat, action)
			if (Rules.check(s, action) == "") != ref_ok:
				disagreements += 1
				if disagreements < 4:
					_fail("engine and referee disagree on %s in table %s builds %s hand %s (referee %s, engine '%s')" % [str(action), str(s["table"]), str(s["builds"]), str(hand), str(ref_ok), Rules.check(s, action)])
			elif ref_ok:
				legal.append(action)
	_check(disagreements == 0, "%d disagreements with the referee in one position" % disagreements)
	return legal


func _test_capture_lists() -> void:
	# Named: largest first, and no more than 64.
	var many := _pos("Tc 2c", "", "Ac Ad Ah As 2d 2h 2s 3c 3d 3h 3s 4c 4d")
	var list: Array = Rules.captures_for(many, _c("Tc"))
	_check(list.size() == 64, "capped at 64, got %d" % list.size())
	var sizes: Array = list.map(func(a: Dictionary) -> int: return a["loose"].size())
	var ordered := sizes.duplicate()
	ordered.sort()
	ordered.reverse()
	_check(sizes == ordered, "largest captures first")
	for a in list:
		if Rules.check(many, a) != "":
			_fail("captures_for offers an illegal capture %s" % str(a))
			break
	_check(Rules.captures_for(many, _c("5c")) == [] and Rules.builds_for(many, _c("5c")) == [], "a card not held has no moves")

	# Random small positions: the lists and check() against every possible action.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var done := 0
	var n := 0
	while done < BRUTE_POSITIONS:
		n += 1
		var s: Dictionary = Rules.new_hand(70000 + n, n % 2, {})
		var stop := rng.randi_range(0, 30)
		for i in 48:
			if s["over"] or (i >= stop and s["table"].size() <= 6 and (not s["builds"].is_empty() or done % 3 == 0)):
				break
			var action := _random_action(s, rng)
			if action.is_empty():
				break
			s = Rules.apply(s, action)["state"]
		if s["over"] or s["table"].size() > 6:
			continue
		done += 1
		var brute := _brute(s)
		var listed: Array = Rules.legal_actions(s)
		var brute_keys := {}
		for a in brute:
			brute_keys[_key(a)] = true
		var listed_keys := {}
		for a in listed:
			listed_keys[_key(a)] = true
		_check(listed_keys.size() == listed.size(), "legal_actions repeats itself: %s" % str(listed))
		_check(listed_keys.size() == brute_keys.size() and brute_keys.has_all(listed_keys.keys()), "legal_actions %d, brute force %d, in %s / %s" % [listed_keys.size(), brute_keys.size(), str(s["table"]), str(s["builds"])])
		# Every legal action is found again from its own selection.
		for a in brute:
			if a["type"] == "trail":
				continue
			var ids: Array = a["builds"] if a["type"] == "capture" else ([] if a["onto"] == -1 else [a["onto"]])
			var found: Array = Rules.action_for_selection(s, a["card"], a["loose"], ids)
			if not found.has(a):
				_fail("selection of %s does not offer it: %s" % [str(a), str(found)])
				break
			for f in found:
				if f["loose"] != a["loose"] or Rules.check(s, f) != "":
					_fail("selection offers %s for %s" % [str(f), str(a)])
	_finished += 1


## A table nobody takes from grows past what can be listed subset by subset. The lists must still come
## quickly, hold only legal moves and reach the large takes.
func _test_huge_table() -> void:
	var s: Dictionary = Rules.new_hand(1, 1, {})
	var hand := _cs("Ts 8s 3s As")
	s["hands"] = [hand, _cs("2s")]
	var table: Array = []
	for suit in 3:
		for rank in 10:
			table.append(suit * 13 + rank)
	s["table"] = table
	var started := Time.get_ticks_msec()
	var all: Array = Rules.legal_actions(s)
	var took := Time.get_ticks_msec() - started
	_check(took < 2000, "30 loose cards: the lists took %d ms" % took)
	var illegal := 0
	for action in all:
		if Rules.check(s, action) != "":
			illegal += 1
	_check(illegal == 0, "%d listed moves on a huge table are illegal" % illegal)
	for card in hand:
		var takes: Array = Rules.captures_for(s, card)
		var builds: Array = Rules.builds_for(s, card)
		_check(not takes.is_empty() and takes.size() <= 64 and builds.size() <= 64, "list sizes for card %d: %d, %d" % [card, takes.size(), builds.size()])
	# Every card here sums to 165: 29 of the 30 go with a ten, all but one five.
	var best: Array = Rules.captures_for(s, _c("Ts"))[0]["loose"]
	_check(best.size() == 29, "the largest take of a ten holds %d cards" % best.size())
	_check(Rules.action_for_selection(s, _c("Ts"), best, []).has({"type": "capture", "card": _c("Ts"), "loose": best, "builds": []}), "a 29-card selection")
	started = Time.get_ticks_msec()
	_check(Rules.why_not(s, _c("Ts"), table, []) == "sum", "all 30 do not add to tens")
	_check(Time.get_ticks_msec() - started < 2000, "why_not on 30 cards took %d ms" % (Time.get_ticks_msec() - started))
	_finished += 1


# ---- tens of thousands of hands ---------------------------------------------------------------------

## One legal move, weighted towards builds so that every kind of build comes up often.
func _random_action(s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var hand: Array = s["hands"][s["turn"]]
	var start := rng.randi() % hand.size()
	for k in hand.size():
		var card: int = hand[(start + k) % hand.size()]
		var captures: Array = Rules.captures_for(s, card)
		var builds: Array = Rules.builds_for(s, card)
		var trail := {"type": "trail", "card": card}
		var w_take := 5 if not captures.is_empty() else 0
		var w_build := 6 if not builds.is_empty() else 0
		var w_trail := 3 if Rules.check(s, trail) == "" else 0
		if w_take + w_build + w_trail == 0:
			continue
		var roll := rng.randi() % (w_take + w_build + w_trail)
		if roll < w_take:
			return captures[rng.randi() % captures.size()]
		if roll < w_take + w_build:
			return builds[rng.randi() % builds.size()]
		return trail
	return {}


func _test_random_hands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var moves := 0
	var replays := 0
	var started := Time.get_ticks_msec()
	for n in HANDS:
		var dealer := n & 1
		var options := {"sweeps": (n % 5) != 0, "to_11": (n % 2) == 0}
		var hand_seed := n * 104729 - 500000
		var s: Dictionary = Rules.new_hand(hand_seed, dealer, options)
		var ref := _ref_new(s)
		var problem := _ref_compare(ref, s)
		var guard := 0
		while problem == "" and not s["over"]:
			guard += 1
			if guard > 48:
				problem = "a hand of more than 48 moves"
				break
			var action := _random_action(s, rng)
			if action.is_empty():
				problem = "no legal action and the hand is not over"
				break
			var seat: int = s["turn"]
			if not _ref_legal(s["hands"][seat], s["table"], s["builds"], seat, action):
				problem = "the referee refuses %s (table %s builds %s hand %s)" % [str(action), str(s["table"]), str(s["builds"]), str(s["hands"][seat])]
				break
			var kept := var_to_str(s) if moves % 997 == 0 else ""
			var result: Dictionary = Rules.apply(s, action)
			if result.has("error"):
				problem = "apply refused a listed action: %s" % result["error"]
				break
			if kept != "" and var_to_str(s) != kept:
				problem = "apply changed the state it was given"
				break
			_ref_apply(ref, s, action)
			s = result["state"]
			moves += 1
			problem = _ref_compare(ref, s)
			if problem == "":
				problem = _ref_refused_raises(s)
		if problem == "":
			if s["log"].size() != 48:
				problem = "a finished hand has %d moves" % s["log"].size()
			var score: Dictionary = Rules.score(s)
			var want := _ref_totals(ref, options["sweeps"])
			if score["total"] != want:
				problem = "score %s, referee %s" % [str(score["total"]), str(want)]
			var sums := [0, 0]
			for line in score["lines"]:
				if line["seat"] >= 0:
					sums[line["seat"]] += line["points"]
					for card in line["cards"]:
						if line["key"] != "sweep" and not s["taken"][line["seat"]].has(card):
							problem = "a %s line names a card the side never took" % line["key"]
				elif line["points"] != 0:
					problem = "points for nobody"
			if sums != score["total"]:
				problem = "the lines do not add up to the total"
			if s["taken"][0].size() + s["taken"][1].size() + s["table"].size() != 52:
				problem = "cards missing at the end"
		if problem == "" and n % 25 == 0:
			var again: Dictionary = Rules.replay(hand_seed, dealer, options, s["log"])
			replays += 1
			if again["error"] != "" or again["state"] != s:
				problem = "replay gives another state (%s)" % again["error"]
		_check(problem == "", "hand %d (seed %d): %s" % [n, hand_seed, problem])
		if problem != "" and _failures > 20:
			break
	var kinds: Array = _seen.keys()
	kinds.sort()
	var summary := PackedStringArray()
	for kind in kinds:
		summary.append("%s %d" % [kind, _seen[kind]])
	print("  %d random hands, %d moves, %d replayed, %.1f s" % [HANDS, moves, replays, (Time.get_ticks_msec() - started) / 1000.0])
	print("  " + ", ".join(summary))
	for kind in ["sweep", "face capture", "build taken", "new build", "added to a build", "raised", "raise onto a taken value refused", "multiple build", "residue"]:
		_check(_seen.get(kind, 0) > 0, "the random hands never saw: " + kind)
	_finished += 1
