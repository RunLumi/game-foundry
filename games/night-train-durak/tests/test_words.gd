extends SceneTree
## The hint's words: every reason key ai.gd can give has a sentence, in English and in the
## string table, and over many seeded hands every reason that can be checked from what the
## player has seen is true for the real cards (Ai.why_holds). Prints checks=N failures=M.
const Rules = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Words = preload("res://scripts/words.gd")
const KEYS := ["why_lowest_beats", "why_none_higher", "why_cheapest_rank", "why_keep_trumps", "why_take_cheap", "why_must_take",
	"why_pass_nothing_fits", "why_pass_keep", "why_transfer", "why_low_lead", "why_low_trump", "why_pair", "why_cannot_beat",
	"why_take_not_all", "why_sharp"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	var sentences := {}
	for key in KEYS:
		var text: String = Words.WHY.get(key, "")
		expect(text.length() > 8 and text.ends_with("."), "%s has a sentence: %s" % [key, text])
		expect(table.has(text), "%s: the sentence is in the string table" % key)
		expect(Words.why({"why": key}) == text, "%s: Words.why gives it" % key)
		expect(not sentences.has(text), "%s: its sentence is its own" % key)
		sentences[text] = true
		expect(text.split(" ").size() <= 10 and not text.contains("!"), "%s: one short plain sentence" % key)
	for key in Words.WHY:
		expect(KEYS.has(key), "no sentence without a reason key (%s)" % key)
	for key in Ai.CHECKABLE:
		expect(KEYS.has(key), "the checkable reason %s is a known key" % key)
	for key in KEYS:
		expect(Ai.CHECKABLE.has(key), "the reason %s is one Ai.why_holds checks in full" % key)
	for kind in Ai.REASONS:
		for key in Ai.REASONS[kind]:
			expect(KEYS.has(key), "a reason tried for %s has a sentence (%s)" % [kind, key])
	expect(Words.why({"why": "why_not_a_reason"}) == Words.WHY["why_sharp"], "an unknown key gives the one sentence that is always true")
	# Many hands: each hint is legal, has a known reason, and a checkable reason holds.
	var met := {}
	var hints := 0
	for seed_value in range(1, 121):
		var players := 2 + seed_value % 3
		var opts := {"transfer": seed_value % 2 == 0, "neighbours_only": seed_value % 5 == 0, "first_five": seed_value % 3 != 0}
		var s: Dictionary = Rules.new_hand(players, seed_value, opts)
		var guard := 0
		while s["phase"] != "over" and guard < 500:
			guard += 1
			var seat: int = s["turn"]
			var view: Dictionary = Rules.view(s, seat)
			var move: Dictionary
			if seat == 0:
				var h: Dictionary = Ai.hint(view)
				hints += 1
				var why := str(h.get("why", ""))
				move = h.get("move", {})
				var ok := KEYS.has(why) and Rules.is_legal(s, move)
				if not ok:
					expect(false, "seed %d: the hint is a legal move with a known reason (%s, %s)" % [seed_value, why, str(move)])
					move = Rules.legal(s)[0]
				else:
					met[why] = int(met.get(why, 0)) + 1
					if not Ai.why_holds(view, h):
						expect(false, "seed %d: '%s' is true for the cards (%s)" % [seed_value, Words.WHY[why], str(h)])
					# The sentences the review found false, checked here against the cards themselves.
					var card := int(move.get("c", -1))
					var trump: int = s["trump"]
					var trumps := 0
					for held: int in s["hands"][0]:
						trumps += 1 if held / 9 == trump else 0
					if why == "why_low_lead":
						expect(card / 9 != trump, "seed %d: \"your lowest card that is not a trump\" is not said of a trump" % seed_value)
					if why == "why_keep_trumps":
						expect(trumps > 0 and str(move["t"]) == "pass", "seed %d: \"keeps your trumps\" is said of passing with a trump in hand" % seed_value)
					if why == "why_take_cheap":
						var beatable := true
						for pair: Array in s["table"]:
							var any := int(pair[1]) >= 0
							for held: int in s["hands"][0]:
								any = any or Rules.beats(held, pair[0], trump)
							beatable = beatable and any
						expect(beatable, "seed %d: \"taking is cheaper\" is not said when a card cannot be beaten at all" % seed_value)
					if why == "why_none_higher":
						expect(str(move["t"]) == "attack", "seed %d: \"nobody has a higher card\" is said of an attack only" % seed_value)
						for seat_other in range(1, players):
							for held: int in s["hands"][seat_other]:
								expect(not Rules.beats(held, card, trump), "seed %d: and then nobody can beat it, with a trump either" % seed_value)
			else:
				move = Ai.choose(view, seed_value % 3, seed_value * 31 + guard)
			s = Rules.play(s, move)
		expect(s["phase"] == "over", "seed %d: the hand ends" % seed_value)
	expect(hints > 300, "hints were asked for (%d)" % hints)
	for key in ["why_lowest_beats", "why_low_lead", "why_cheapest_rank"]:
		expect(int(met.get(key, 0)) > 0, "the reason %s came up (%d times)" % [key, int(met.get(key, 0))])
	print("hints=%d reasons=%s" % [hints, str(met)])
	# A false reason is caught: the check is a real one.
	var s2: Dictionary = Rules.new_hand(2, 3, {"transfer": false, "neighbours_only": false, "first_five": true})
	var v2: Dictionary = Rules.view(s2, int(s2["turn"]))
	var hand: Array = Rules.sort_hand(v2["hand"], v2["trump"])
	expect(not Ai.why_holds(v2, {"move": {"t": "attack", "c": hand[-1]}, "why": "why_low_lead", "args": [hand[-1]]}), "calling the highest card the lowest does not hold")
	_done()
