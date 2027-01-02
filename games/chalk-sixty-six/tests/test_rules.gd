extends SceneTree
## The rules of the hand. First the written rules one by one on built positions, then whole random
## hands (C66_HANDS, default 200,000, spread over threads) where a second referee, written in this
## file from docs/RULES-NOTES.md and sharing no code with scripts/rules.gd, must agree on every set
## of legal actions, every trick winner, every score and every result.

const Rules = preload("res://scripts/rules.gd")
const Deal = preload("res://scripts/deal.gd")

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
	unit_cards()
	unit_marriage()
	unit_exchange_close()
	unit_draw()
	unit_game_points()
	unit_close_results()
	unit_claims()
	unit_refusals()
	unit_bummerl()
	var unit_checks := checks
	var hands: int = int(OS.get_environment("C66_HANDS")) if OS.get_environment("C66_HANDS") != "" else 200000
	var threads: int = clampi(OS.get_processor_count(), 1, 8)
	if OS.get_environment("C66_THREADS") != "":
		threads = maxi(1, int(OS.get_environment("C66_THREADS")))
	var pool: Array = []
	var per := int(ceil(float(hands) / threads))
	for k in threads:
		var th := Thread.new()
		th.start(_chunk.bind(k, mini(per, hands - k * per)))
		pool.append(th)
	var total := {"hands": 0, "actions": 0, "checks": 0, "fails": [], "reasons": {}, "gp": {}, "closed": 0,
		"marriages": 0, "exchanges": 0, "roundtrips": 0, "refused": 0}
	for th: Thread in pool:
		var r: Dictionary = th.wait_to_finish()
		for key in ["hands", "actions", "checks", "closed", "marriages", "exchanges", "roundtrips", "refused"]:
			total[key] += r[key]
		total["fails"].append_array(r["fails"])
		for key in r["reasons"]:
			total["reasons"][key] = int(total["reasons"].get(key, 0)) + int(r["reasons"][key])
		for key in r["gp"]:
			total["gp"][key] = int(total["gp"].get(key, 0)) + int(r["gp"][key])
	checks += int(total["checks"])
	for msg in total["fails"]:
		expect(false, msg)
	expect(int(total["hands"]) == hands, "played %d of %d hands" % [total["hands"], hands])
	for why in ["claim", "wrong_claim", "last_trick", "close_failed", "close_beaten"]:
		expect(int(total["reasons"].get(why, 0)) > 0, "no random hand ended with " + why)
	for g in ["1", "2", "3"]:
		expect(int(total["gp"].get(g, 0)) > 0, "no random hand was worth %s" % g)
	print("unit checks: %d" % unit_checks)
	print("random hands: %d, actions %d, closed %d, marriages %d, exchanges %d, save round trips %d, refused actions tried %d"
		% [total["hands"], total["actions"], total["closed"], total["marriages"], total["exchanges"],
			total["roundtrips"], total["refused"]])
	print("ends: %s   game points: %s   threads: %d" % [str(total["reasons"]), str(total["gp"]), threads])
	print("checks=%d failures=%d seconds=%.1f" % [checks, failures, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


# ---------------------------------------------------------------- built positions

const J := 0
const Q := 1
const K := 2
const T := 3
const A := 4


func c(s: int, r: int) -> int:
	return s * 5 + r


## A position with these hands; seat `turn` is on lead. Cards not named are split into the two
## won piles only when `tricks` says so (the built positions do not need the piles).
func craft(h0: Array, h1: Array, talon: Array, trump_card: int, trump_suit: int, turn: int, extra: Dictionary = {}) -> Dictionary:
	var st: Dictionary = Rules.new_hand(1, 1 - turn, {})
	st["hands"] = [h0.duplicate(), h1.duplicate()]
	st["talon"] = talon.duplicate()
	st["trump_card"] = trump_card
	st["trump_suit"] = trump_suit
	st["turn"] = turn
	st["leader"] = turn
	for key in extra:
		st[key] = extra[key]
	return st


func act(st: Dictionary, a: Dictionary) -> Dictionary:
	var r: Dictionary = Rules.apply(st, a)
	expect(r["ok"], "expected legal: %s, got %s" % [str(a), r["error"]])
	return r["state"]


func play(st: Dictionary, card: int) -> Dictionary:
	return act(st, {"type": "play", "card": card})


func has_action(st: Dictionary, a: Dictionary) -> bool:
	for x: Dictionary in Rules.legal_actions(st):
		if x == a:
			return true
	return false


func unit_cards() -> void:
	expect(Rules.points(c(0, J)) == 2 and Rules.points(c(1, Q)) == 3 and Rules.points(c(2, K)) == 4
		and Rules.points(c(3, T)) == 10 and Rules.points(c(0, A)) == 11, "card points 2 3 4 10 11")
	var sum := 0
	for card in 20:
		sum += Rules.points(card)
		expect(Rules.card(Rules.suit(card), Rules.rank(card)) == card, "suit and rank of %d" % card)
	expect(sum == 120, "120 card points in the pack")
	# led suit's higher card wins unless a trump is played (trump = suit 3)
	expect(Rules.beats(c(0, K), c(0, T), 3), "ten beats king of the led suit")
	expect(Rules.beats(c(0, T), c(0, A), 3), "ace beats ten")
	expect(not Rules.beats(c(0, T), c(0, K), 3), "king does not beat ten")
	expect(not Rules.beats(c(0, J), c(1, A), 3), "another plain suit never wins")
	expect(Rules.beats(c(0, A), c(3, J), 3), "a trump beats a plain ace")
	expect(not Rules.beats(c(3, J), c(0, A), 3), "a plain ace does not beat a led trump")
	expect(Rules.beats(c(3, J), c(3, Q), 3), "higher trump beats led trump")
	# follow and beat: higher of suit, else suit, else trump, else anything
	var hand := [c(0, J), c(0, A), c(1, K), c(3, J)]
	expect(Rules.strict_replies(hand, c(0, K), 3) == [c(0, A)], "must beat with the higher card of the suit")
	expect(Rules.strict_replies(hand, c(1, A), 3) == [c(1, K)], "must follow suit when it cannot beat")
	expect(Rules.strict_replies(hand, c(2, J), 3) == [c(3, J)], "must trump when void")
	expect(Rules.strict_replies([c(0, J), c(1, K)], c(2, J), 3).size() == 2, "any card when void and no trump")
	expect(Rules.strict_replies(hand, c(0, T), 3) == [c(0, A)], "ace over ten")
	expect(Rules.strict_replies([c(0, J), c(0, Q), c(3, A)], c(0, K), 3).size() == 2, "following suit comes before trumping")
	# the deal: 5 + 5 + trump + 9, forehand leads
	for dealer in 2:
		var st: Dictionary = Rules.new_hand(77, dealer, {})
		expect(st["hands"][0].size() == 5 and st["hands"][1].size() == 5 and st["talon"].size() == 9, "5, 5 and 9 cards")
		expect(Rules.talon_count(st) == 10, "ten cards to draw with the trump card")
		expect(int(st["turn"]) == 1 - dealer and st["phase"] == "lead", "the non-dealer leads")
		expect(Rules.suit(int(st["trump_card"])) == int(st["trump_suit"]), "trump suit is the face-up card's")
		expect(st["pack"] == Deal.shuffle(77), "the pack is the shuffle of the seed and nothing else")
		expect(st["seed"] == "77", "seed kept as text")
	var a: Dictionary = Rules.new_hand(5, 0, {"auto_claim": [false, true], "tournament_close": true})
	var b: Dictionary = Rules.new_hand(5, 0, {})
	expect(a["pack"] == b["pack"] and a["hands"] == b["hands"], "options do not change the cards")
	# talon open: any card may be played
	var open: Dictionary = craft([c(0, K), c(1, J)], [c(0, A), c(0, J), c(2, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	open = play(open, c(0, K))
	expect(Rules.legal_actions(open).size() == 3, "talon open: the follower may play any card")
	expect(not Rules.is_strict(open), "talon open is not strict")


func unit_marriage() -> void:
	# 20 shown without a trick does not count until a trick is won; a later trick makes it count
	var st: Dictionary = craft([c(0, Q), c(0, K), c(1, J)], [c(0, A), c(2, J), c(2, Q)],
		[c(1, A), c(1, T), c(1, Q), c(1, K), c(2, A)], c(3, A), 3, 0)
	expect(has_action(st, {"type": "marriage", "suit": 0, "card": c(0, Q)}), "marriage offered with the queen")
	expect(has_action(st, {"type": "marriage", "suit": 0, "card": c(0, K)}), "marriage offered with the king")
	var r: Dictionary = Rules.apply(st, {"type": "marriage", "suit": 0, "card": c(0, Q)})
	expect(r["ok"] and r["events"][0]["type"] == "marriage" and int(r["events"][0]["value"]) == 20
		and r["events"][0]["counted"] == false, "marriage event: 20, not yet counted")
	expect(r["events"][1] == {"type": "play", "seat": 0, "card": c(0, Q)}, "the queen is led")
	st = r["state"]
	expect(Rules.score(st, 0) == 0 and int(st["marriage_points"][0]) == 20, "20 waits for a trick")
	expect(st["shown"][0] == [c(0, K)], "the king has been seen")
	st = play(st, c(0, A))  # seat 1 takes the queen
	expect(int(st["turn"]) == 1 and Rules.score(st, 0) == 0 and Rules.score(st, 1) == 14, "loser of the trick still has 0")
	st = play(st, c(2, J))
	r = Rules.apply(st, {"type": "play", "card": c(0, K)})  # not a trump, other suit: seat 1 wins again
	st = r["state"]
	expect(Rules.score(st, 0) == 0, "still no trick, still 0")
	st = play(st, c(2, Q))
	var hand0: Array = st["hands"][0]
	# give seat 0 a trump to win a trick with
	st["hands"][0] = [c(3, J)] + hand0.slice(1)
	r = Rules.apply(st, {"type": "play", "card": c(3, J)})
	st = r["state"]
	expect(int(st["tricks"][0]) == 1 and Rules.score(st, 0) == 20 + 3 + 2, "the 20 counts once a trick is won")
	var counted := false
	for e: Dictionary in r["events"]:
		counted = counted or (e["type"] == "marriage_counted" and int(e["seat"]) == 0 and int(e["value"]) == 20)
	expect(counted, "marriage_counted event")
	# 40 in trumps, and going out at once with a trick in hand
	st = craft([c(3, Q), c(3, K)], [c(0, A), c(0, J)], [c(1, A), c(1, T)], c(3, A), 3, 0,
		{"tricks": [1, 0], "trick_points": [26, 0], "trick_no": 1})
	r = Rules.apply(st, {"type": "marriage", "suit": 3, "card": c(3, K)})
	expect(r["state"]["phase"] == "over" and int(r["state"]["result"]["winner"]) == 0
		and int(r["state"]["result"]["game_points"]) == 3 and r["state"]["result"]["reason"] == "claim",
		"40 with 26 is 66: out at once, opponent without a trick gives 3")
	# the same without a trick: play goes on
	st = craft([c(3, Q), c(3, K)], [c(0, A), c(0, J)], [c(1, A), c(1, T)], c(3, A), 3, 0)
	r = Rules.apply(st, {"type": "marriage", "suit": 3, "card": c(3, K)})
	expect(r["state"]["phase"] == "follow" and Rules.score(r["state"], 0) == 0, "40 without a trick does not end the hand")
	# only on lead, only with both cards, only leading one of them
	st = craft([c(0, Q), c(0, K), c(1, J)], [c(2, Q), c(2, K), c(2, J)], [c(1, A), c(1, T)], c(3, A), 3, 0)
	expect(Rules.apply(st, {"type": "marriage", "suit": 0, "card": c(1, J)})["error"] == "no_marriage", "must lead king or queen")
	expect(Rules.apply(st, {"type": "marriage", "suit": 1, "card": c(1, J)})["error"] == "no_marriage", "needs king and queen")
	var f: Dictionary = play(st, c(1, J))
	expect(Rules.apply(f, {"type": "marriage", "suit": 2, "card": c(2, Q)})["error"] == "no_marriage", "the follower cannot show a marriage")
	# allowed after closing and after the talon is used up
	st = craft([c(0, Q), c(0, K)], [c(2, Q), c(2, J)], [], -1, 3, 0)
	expect(has_action(st, {"type": "marriage", "suit": 0, "card": c(0, K)}), "marriage with the talon used up")


func unit_exchange_close() -> void:
	var tj := c(3, J)
	var st: Dictionary = craft([tj, c(0, K)], [c(0, A), c(0, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	expect(has_action(st, {"type": "exchange"}), "jack exchange on lead with the talon open")
	var r: Dictionary = Rules.apply(st, {"type": "exchange"})
	expect(r["ok"] and r["state"]["hands"][0].has(c(3, A)) and not r["state"]["hands"][0].has(tj)
		and int(r["state"]["trump_card"]) == tj and int(r["state"]["turn"]) == 0 and r["state"]["phase"] == "lead",
		"exchange swaps the cards and the same seat still leads")
	expect(r["state"]["shown"][0] == [c(3, A)] and int(r["state"]["exchanged_by"]) == 0, "the taken card has been seen")
	expect(not has_action(r["state"], {"type": "exchange"}), "no second exchange")
	# first lead of the hand: allowed (soft rules)
	var fresh: Dictionary = Rules.new_hand(3, 0, {})
	var t: int = fresh["trump_suit"]
	fresh["hands"][1][0] = c(t, J) if int(fresh["trump_card"]) != c(t, J) else fresh["hands"][1][0]
	if int(fresh["trump_card"]) != c(t, J):
		expect(has_action(fresh, {"type": "exchange"}), "forehand may exchange before the first lead")
	expect(has_action(fresh, {"type": "close"}), "forehand may close before the first lead")
	# one face-down card on the trump card: exchange yes, close no
	st = craft([tj, c(0, K)], [c(0, A), c(0, J)], [c(1, A)], c(3, A), 3, 0)
	expect(has_action(st, {"type": "exchange"}), "exchange with one face-down card left")
	expect(not has_action(st, {"type": "close"}) and Rules.apply(st, {"type": "close"})["error"] == "no_close",
		"no closing with one face-down card left")
	st = craft([tj, c(0, K)], [c(0, A), c(0, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	expect(has_action(st, {"type": "close"}), "closing with three face-down cards left")
	# talon used up: neither
	st = craft([tj, c(0, K)], [c(0, A), c(0, J)], [], -1, 3, 0)
	expect(Rules.apply(st, {"type": "exchange"})["error"] == "no_exchange" and Rules.apply(st, {"type": "close"})["error"] == "no_close",
		"no exchange and no closing once the talon is used up")
	# the follower can do neither
	st = craft([c(0, K), c(1, K)], [tj, c(0, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	var f: Dictionary = play(st, c(0, K))
	expect(Rules.apply(f, {"type": "exchange"})["error"] == "no_exchange" and Rules.apply(f, {"type": "close"})["error"] == "no_close",
		"only the leader exchanges or closes")
	# exchange, then close, then lead; after closing nobody draws and play is strict
	st = craft([tj, c(0, K), c(2, A)], [c(0, A), c(0, J), c(2, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0,
		{"tricks": [0, 1], "trick_points": [0, 20], "trick_no": 1})
	st = act(st, {"type": "exchange"})
	r = Rules.apply(st, {"type": "close"})
	st = r["state"]
	expect(r["events"] == [{"type": "close", "seat": 0}], "close event")
	expect(st["closed"] and int(st["closer"]) == 0 and int(st["close_points"]) == 20 and int(st["close_tricks"]) == 1,
		"closing notes the opponent's points and tricks")
	expect(int(st["trump_card"]) == tj and Rules.talon_count(st) == 4, "the cards stay where they are")
	expect(not has_action(st, {"type": "exchange"}) and not has_action(st, {"type": "close"}), "closed: no exchange, no second close")
	st = play(st, c(0, K))
	expect(Rules.legal_actions(st) == [{"type": "play", "card": c(0, A)}], "closed: the follower must beat")
	expect(Rules.apply(st, {"type": "play", "card": c(0, J)})["error"] == "must_follow", "closed: a lower card is refused")
	st = play(st, c(0, A))
	expect(st["hands"][0].size() == 2 and st["hands"][1].size() == 2 and st["talon"].size() == 3, "closed: nobody draws")


func unit_draw() -> void:
	# winner draws first, then the loser
	var st: Dictionary = craft([c(0, K), c(1, J)], [c(0, A), c(2, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	st = play(st, c(0, K))
	var r: Dictionary = Rules.apply(st, {"type": "play", "card": c(0, A)})
	st = r["state"]
	expect(st["hands"][1].has(c(1, A)) and st["hands"][0].has(c(1, T)), "winner draws the top card, loser the next")
	expect(st["draws"] == [1, 0] and int(st["turn"]) == 1 and int(st["leader"]) == 1, "the winner leads")
	expect(r["events"][1]["type"] == "trick" and int(r["events"][1]["winner"]) == 1 and int(r["events"][1]["points"]) == 15, "trick event")
	expect(r["events"][2] == {"type": "draw", "seat": 1, "card": c(1, A), "from": "talon"}, "draw event of the winner")
	# the last face-down card to the winner, the face-up card to the loser
	st = play(st, c(2, J))
	r = Rules.apply(st, {"type": "play", "card": c(1, J)})
	st = r["state"]
	expect(int(st["turn"]) == 1 and st["hands"][1].has(c(1, Q)) and st["hands"][0].has(c(3, A)),
		"last draw: winner the face-down card, loser the trump card")
	expect(int(st["trump_card"]) == -1 and int(st["trump_taken_by"]) == 0 and Rules.talon_count(st) == 0, "talon used up")
	expect(st["shown"][0].has(c(3, A)), "the trump card taken has been seen")
	expect(r["events"].has({"type": "talon_empty"}), "talon_empty event")
	expect(Rules.is_strict(st), "strict play once the talon is used up")
	st = play(st, c(1, A))
	expect(Rules.legal_actions(st) == [{"type": "play", "card": c(1, T)}], "talon used up: must follow suit")


func _end_with(loser_points: int, loser_tricks: int) -> Dictionary:
	# seat 0 wins its next trick (ace of trumps over a jack) and reaches 66
	var st: Dictionary = craft([c(3, A), c(0, K)], [c(1, J), c(0, J)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [2, loser_tricks], "trick_points": [53, loser_points], "trick_no": 2 + loser_tricks})
	st = play(st, c(3, A))
	return play(st, c(1, J))["result"]


func unit_game_points() -> void:
	var res: Dictionary = _end_with(33, 2)
	expect(int(res["winner"]) == 0 and int(res["game_points"]) == 1 and res["reason"] == "claim", "loser on 33: 1 game point")
	expect(int(_end_with(32, 2)["game_points"]) == 2, "loser on 32: 2 game points")
	expect(int(_end_with(40, 3)["game_points"]) == 1, "loser on 40: 1")
	expect(int(_end_with(4, 1)["game_points"]) == 2, "loser with a trick under 33: 2")
	expect(int(_end_with(0, 0)["game_points"]) == 3, "loser without a trick: 3")
	# a loser with a shown marriage but no trick has no points and gives 3
	var st: Dictionary = craft([c(3, A), c(0, K)], [c(1, J), c(0, J)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [2, 0], "trick_points": [53, 0], "marriage_points": [0, 40], "trick_no": 2})
	st = play(play(st, c(3, A)), c(1, J))
	expect(int(st["result"]["game_points"]) == 3 and st["result"]["points"] == [66, 0], "40 without a trick counts nothing")
	# talon used up and nobody reaches 66: the last trick wins 1
	st = craft([c(0, K)], [c(0, Q)], [], -1, 3, 0, {"tricks": [4, 5], "trick_points": [48, 65], "trick_no": 9})
	st = play(play(st, c(0, K)), c(0, Q))
	expect(st["result"] == {"over": true, "winner": 0, "game_points": 1, "reason": "last_trick", "points": [55, 65],
		"tricks": [5, 5], "closer": -1}, "last trick wins 1 when nobody has 66")
	# counting on: 66 on a won trick ends the hand even when it is not the last
	st = craft([c(3, A), c(0, K)], [c(1, J), c(0, J)], [], -1, 3, 0, {"tricks": [2, 2], "trick_points": [53, 40], "trick_no": 4})
	st = play(play(st, c(3, A)), c(3 - 2, J))
	expect(st["phase"] == "over" and st["hands"][0].size() == 1, "out at 66 with cards still in hand")
	var ev_res: Dictionary = Rules.hand_result(st)
	expect(ev_res == st["result"] and Rules.hand_result(craft([1], [2], [], -1, 3, 0))["over"] == false, "hand_result")


func unit_close_results() -> void:
	# closer wins: the opponent's points and tricks at the moment of closing decide
	var base := {"tricks": [2, 1], "trick_points": [40, 20], "trick_no": 3}
	var st: Dictionary = craft([c(3, A), c(3, T), c(0, A)], [c(0, T), c(1, T), c(1, A)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0, base)
	st = act(st, {"type": "close"})
	st = play(play(st, c(0, A)), c(0, T))  # 40 + 21 = 61, forced reply
	expect(st["phase"] == "lead" and int(st["turn"]) == 0, "closer goes on")
	var lost: Dictionary = play(play(st, c(3, A)), c(1, T))
	expect(lost["result"]["reason"] == "claim" and int(lost["result"]["winner"]) == 0 and int(lost["result"]["game_points"]) == 2,
		"closer wins: opponent had 20 when it closed, so 2")
	# tournament switch: the end of the hand decides. Give the opponent a trick after closing.
	st = craft([c(3, A), c(3, T), c(0, K)], [c(0, T), c(1, T), c(1, A)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0, base)
	st["options"]["tournament_close"] = true
	st = act(st, {"type": "close"})
	st = play(play(st, c(0, K)), c(0, T))  # opponent now 34
	st = play(play(st, c(1, T)), c(3, T))  # closer 60
	st = play(play(st, c(3, A)), c(1, A))  # closer 82
	expect(int(st["result"]["game_points"]) == 1 and int(st["result"]["winner"]) == 0, "tournament: opponent's 34 at the end gives 1")
	st = craft([c(3, A), c(3, T), c(0, K)], [c(0, T), c(1, T), c(1, A)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0, base)
	st = act(st, {"type": "close"})
	st = play(play(st, c(0, K)), c(0, T))
	st = play(play(st, c(1, T)), c(3, T))
	st = play(play(st, c(3, A)), c(1, A))
	expect(int(st["result"]["game_points"]) == 2, "default: opponent's 20 at closing gives 2")
	# closer runs out of cards under 66: opponent 2, or 3 if it had no trick when the talon closed
	for had in [0, 1]:
		st = craft([c(0, J), c(1, J)], [c(0, Q), c(1, Q)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
			{"tricks": [3, had], "trick_points": [30, 20 * had], "trick_no": 3 + had})
		st = act(st, {"type": "close"})
		st = play(play(st, c(0, J)), c(0, Q))
		st = play(play(st, c(1, Q)), c(1, J))
		expect(st["result"]["reason"] == "close_failed" and int(st["result"]["winner"]) == 1
			and int(st["result"]["game_points"]) == (2 if had == 1 else 3), "failed close gives %d" % (2 if had == 1 else 3))
	# closer wins the last trick but stays under 66: still failed
	st = craft([c(0, Q)], [c(0, J)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [3, 1], "trick_points": [40, 20], "trick_no": 4, "closed": true, "closer": 0, "close_points": 20, "close_tricks": 1})
	st = play(play(st, c(0, Q)), c(0, J))
	expect(st["result"]["reason"] == "close_failed" and int(st["result"]["game_points"]) == 2, "no last-trick win after closing")
	# the opponent reaches 66 first: 2 (or 3 by the tricks at closing), however few points the closer has
	st = craft([c(0, Q), c(1, J)], [c(0, A), c(1, Q)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [3, 2], "trick_points": [50, 55], "trick_no": 5})
	st = act(st, {"type": "close"})
	st = play(play(st, c(0, Q)), c(0, A))
	expect(st["result"]["reason"] == "close_beaten" and int(st["result"]["winner"]) == 1 and int(st["result"]["game_points"]) == 2,
		"opponent out first after a close: 2")
	st = craft([c(0, Q), c(1, J)], [c(0, A), c(1, Q)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [3, 0], "trick_points": [50, 0], "marriage_points": [0, 60], "trick_no": 3})
	st = act(st, {"type": "close"})
	st = play(play(st, c(0, Q)), c(0, A))
	expect(st["result"]["reason"] == "close_beaten" and int(st["result"]["game_points"]) == 3, "no trick at closing: 3")


func unit_claims() -> void:
	var manual := {"auto_claim": [false, false], "tournament_close": false}
	# counting off: nothing ends by itself, the leader may claim from the second trick on
	var st: Dictionary = craft([c(3, A), c(0, K)], [c(1, J), c(0, J)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [2, 1], "trick_points": [53, 30], "trick_no": 3, "options": manual})
	expect(has_action(st, {"type": "claim"}), "claim offered on lead")
	var wrong: Dictionary = act(st, {"type": "claim"})
	expect(wrong["result"]["reason"] == "wrong_claim" and int(wrong["result"]["winner"]) == 1 and int(wrong["result"]["game_points"]) == 2,
		"wrong claim: 2 to the opponent")
	st = play(play(st, c(3, A)), c(1, J))
	expect(st["phase"] == "lead" and Rules.score(st, 0) == 66, "counting off: 66 does not end the hand by itself")
	var r: Dictionary = Rules.apply(st, {"type": "claim"})
	expect(r["events"][0] == {"type": "claim", "seat": 0, "points": 66, "ok": true, "auto": false}, "claim event")
	expect(r["state"]["result"]["reason"] == "claim" and int(r["state"]["result"]["game_points"]) == 2, "right claim against 30: 2")
	# wrong claim while the opponent has no trick: 3
	st = craft([c(3, A), c(0, K)], [c(1, J), c(0, J)], [c(2, A), c(2, T), c(2, Q)], c(3, K), 3, 0,
		{"tricks": [1, 0], "trick_points": [20, 0], "trick_no": 1, "options": manual})
	expect(int(act(st, {"type": "claim"})["result"]["game_points"]) == 3, "wrong claim, opponent without a trick: 3")
	# no claim before the first trick, none by the follower, none with counting on
	var first: Dictionary = Rules.new_hand(9, 0, manual)
	expect(not has_action(first, {"type": "claim"}) and Rules.apply(first, {"type": "claim"})["error"] == "no_claim", "no claim before the first trick")
	var follow: Dictionary = play(st, c(0, K))
	expect(Rules.apply(follow, {"type": "claim"})["error"] == "no_claim", "the follower cannot claim")
	var auto: Dictionary = craft([c(3, A)], [c(1, J)], [], -1, 3, 0, {"tricks": [1, 1], "trick_points": [20, 20], "trick_no": 2})
	expect(not has_action(auto, {"type": "claim"}) and Rules.apply(auto, {"type": "claim"})["error"] == "no_claim", "counting on: no claim action")
	# marriage and out in one
	st = craft([c(3, Q), c(3, K)], [c(0, A), c(0, J)], [c(1, A), c(1, T)], c(3, A), 3, 0,
		{"tricks": [1, 0], "trick_points": [26, 0], "trick_no": 1, "options": manual})
	expect(has_action(st, {"type": "marriage", "suit": 3, "card": c(3, Q), "claim": true}), "marriage with claim offered")
	var plain: Dictionary = act(st, {"type": "marriage", "suit": 3, "card": c(3, Q)})
	expect(plain["phase"] == "follow", "counting off: marriage to 66 without a claim goes on")
	var out: Dictionary = act(st, {"type": "marriage", "suit": 3, "card": c(3, Q), "claim": true})
	expect(out["result"]["reason"] == "claim" and int(out["result"]["game_points"]) == 3, "marriage and out")
	st["tricks"] = [0, 0]
	st["trick_points"] = [0, 0]
	st["marriage_points"] = [40, 0]
	st["trick_no"] = 0
	out = act(st, {"type": "marriage", "suit": 3, "card": c(3, Q), "claim": true})
	expect(out["result"]["reason"] == "wrong_claim" and int(out["result"]["winner"]) == 1, "80 shown without a trick is not 66")
	# counting off, last trick: a 66 nobody said is worth nothing; the last trick wins 1 whatever the points
	st = craft([c(0, K)], [c(0, Q)], [], -1, 3, 0, {"tricks": [4, 5], "trick_points": [60, 53], "trick_no": 9, "options": manual})
	st = play(play(st, c(0, K)), c(0, Q))
	expect(st["result"]["reason"] == "last_trick" and int(st["result"]["winner"]) == 0 and int(st["result"]["game_points"]) == 1,
		"last trick to 67, nobody called: last trick wins 1")
	st = craft([c(0, K)], [c(0, Q)], [], -1, 3, 0, {"tricks": [8, 1], "trick_points": [93, 20], "trick_no": 9, "options": manual})
	st = play(play(st, c(0, K)), c(0, Q))
	expect(st["result"]["reason"] == "last_trick" and int(st["result"]["game_points"]) == 1 and st["result"]["points"] == [100, 20],
		"100 card points that were never called still score 1, not 2")
	st = craft([c(0, Q)], [c(0, K)], [], -1, 3, 0, {"tricks": [8, 1], "trick_points": [93, 20], "trick_no": 9, "options": manual})
	st = play(play(st, c(0, Q)), c(0, K))
	expect(st["result"]["reason"] == "last_trick" and int(st["result"]["winner"]) == 1 and int(st["result"]["game_points"]) == 1,
		"the other seat's unsaid 93 does not stop the last trick from winning")
	# the three positions of the review of 2027-01-02, replayed from their seeds
	var replay := func(seed_value: int, dealer: int, keys: String) -> Dictionary:
		var s: Dictionary = Rules.new_hand(seed_value, dealer, manual)
		for key: String in keys.split(" "):
			var a := {"type": "close"}
			if key.begins_with("p"):
				a = {"type": "play", "card": int(key.substr(1))}
			elif key.begins_with("m"):
				a = {"type": "marriage", "suit": int(key.substr(1)) / 5, "card": int(key.substr(1))}
			var got: Dictionary = Rules.apply(s, a)
			expect(got["ok"], "review position %d: %s is accepted (%s)" % [seed_value, key, got["error"]])
			s = got["state"]
		return s["result"]
	var r1: Dictionary = replay.call(715678941370277840, 1, "m7 p1 p11 p16 p5 p6 p3 p18 p17 p0 p14 p10 p15 p19 p4 p8 p2 p13 p9 p12")
	expect(r1.get("reason") == "last_trick" and int(r1.get("game_points", 0)) == 1 and int(r1.get("winner", -1)) == 0,
		"review position 1: an unsaid 66 and the last trick: 1 game point (%s)" % str(r1))
	var r2: Dictionary = replay.call(-4121985639236580306, 1, "p12 p6 c p14 p13 p0 p2 p7 p9 p3 p19 p16 p15")
	expect(r2.get("reason") == "close_failed" and int(r2.get("game_points", 0)) == 3 and int(r2.get("winner", -1)) == 1,
		"review position 2: a closer who never calls 66 has failed: 3 to the opponent (%s)" % str(r2))
	# closed, counting off, the closer takes the last trick to 70 without a word: failed
	st = craft([c(0, K)], [c(0, Q)], [c(2, A), c(2, T)], c(3, K), 3, 0, {"tricks": [3, 1], "trick_points": [63, 10], "trick_no": 4,
		"options": manual, "closed": true, "closer": 0, "close_points": 10, "close_tricks": 1})
	st = play(play(st, c(0, K)), c(0, Q))
	expect(st["result"]["reason"] == "close_failed" and int(st["result"]["winner"]) == 1 and int(st["result"]["game_points"]) == 2,
		"a closer with an unsaid 70 after the last card has failed: 2")
	# ... and the defender's unsaid 66 does not turn that into more than the failed close
	st = craft([c(0, Q)], [c(0, K)], [c(2, A), c(2, T)], c(3, K), 3, 0, {"tricks": [3, 1], "trick_points": [40, 60], "trick_no": 4,
		"options": manual, "closed": true, "closer": 0, "close_points": 10, "close_tricks": 1})
	st = play(play(st, c(0, Q)), c(0, K))
	expect(st["result"]["reason"] == "close_failed" and int(st["result"]["winner"]) == 1 and int(st["result"]["game_points"]) == 2,
		"the defender's unsaid 67: still the failed close, 2")
	# counting on, the same last trick: the engine says it for that seat
	st = craft([c(0, K)], [c(0, Q)], [], -1, 3, 0, {"tricks": [8, 1], "trick_points": [93, 20], "trick_no": 9})
	st = play(play(st, c(0, K)), c(0, Q))
	expect(st["result"]["reason"] == "claim" and int(st["result"]["game_points"]) == 2, "counting on: 66 with the last trick is said for that seat (2 against 20)")
	# wrong claim by the closer: by the tricks at closing
	st = craft([c(0, Q), c(1, J), c(2, J)], [c(0, J), c(1, Q), c(2, Q)], [c(2, A), c(2, T), c(2, K)], c(3, K), 3, 0,
		{"tricks": [2, 0], "trick_points": [30, 0], "trick_no": 2, "options": manual})
	st = act(st, {"type": "close"})
	st = play(play(st, c(1, J)), c(1, Q))  # opponent takes a trick
	st = play(play(st, c(0, J)), c(0, Q))  # closer takes one and leads
	expect(int(act(st, {"type": "claim"})["result"]["game_points"]) == 3, "closer's wrong claim: 3 when the opponent had no trick at closing")


func unit_refusals() -> void:
	var st: Dictionary = craft([c(0, K), c(1, J)], [c(0, A), c(2, J)], [c(1, A), c(1, T), c(1, Q)], c(3, A), 3, 0)
	var before := var_to_str(st)
	for bad in [null, 5, "play", {}, {"type": 3}, {"type": "fly"}, {"type": "play"}, {"type": "play", "card": "x"},
			{"type": "play", "card": 1.5}, {"type": "marriage", "card": 1}]:
		var r: Dictionary = Rules.apply(st, bad)
		expect(not r["ok"] and r["error"] == "bad_action" and r["events"].is_empty(), "bad_action for %s" % str(bad))
		expect(is_same(r["state"], st), "refused: the same state object comes back")
	expect(Rules.apply(st, {"type": "play", "card": c(0, A)})["error"] == "not_in_hand", "not_in_hand")
	expect(Rules.apply(st, {"type": "play", "card": 99})["error"] == "not_in_hand", "no such card")
	expect(Rules.apply(st, {"type": "exchange"})["error"] == "no_exchange", "no_exchange without the jack")
	expect(Rules.apply(st, {"type": "play", "card": float(c(0, K))})["ok"], "a whole float is accepted as a card (JSON)")
	expect(var_to_str(st) == before, "refused and accepted actions leave the given state untouched")
	var over: Dictionary = craft([c(0, K)], [c(0, Q)], [], -1, 3, 0, {"tricks": [4, 5], "trick_points": [48, 65], "trick_no": 9})
	over = play(play(over, c(0, K)), c(0, Q))
	expect(Rules.apply(over, {"type": "play", "card": 1})["error"] == "hand_over" and Rules.legal_actions(over).is_empty()
		and int(over["turn"]) == -1, "nothing after the hand is over")
	# JSON has no ints: normalize brings them back
	var mid: Dictionary = play(Rules.new_hand(-9007199254740993123, 1, {}), Rules.new_hand(-9007199254740993123, 1, {})["hands"][0][0])
	var back: Variant = Rules.normalize(JSON.parse_string(JSON.stringify(mid)))
	expect(var_to_str(back) == var_to_str(mid), "JSON round trip with normalize")
	expect(str_to_var(var_to_str(mid)) == mid, "var_to_str round trip")
	expect(mid["seed"] == "-9007199254740993123" and Deal.shuffle(int(back["seed"])) == mid["pack"], "a 64-bit seed survives JSON")


func unit_bummerl() -> void:
	var m: Dictionary = Rules.new_match(1)
	expect(m["scores"] == [7, 7] and int(m["dealer"]) == 1 and not m["over"], "a Bummerl starts 7:7")
	var win3 := {"over": true, "winner": 0, "game_points": 3}
	var m2: Dictionary = Rules.bummerl_apply(m, win3)
	expect(m2["scores"] == [4, 7] and int(m2["dealer"]) == 0 and int(m2["hands"]) == 1 and m["scores"] == [7, 7], "3 off, deal passes, input untouched")
	expect(Rules.bummerl_apply(m, {"over": false, "winner": -1, "game_points": 0}) == m, "an unfinished hand changes nothing")
	m2 = Rules.bummerl_apply(Rules.bummerl_apply(m2, win3), win3)
	expect(m2["scores"] == [0, 7] and m2["over"] and int(m2["winner"]) == 0 and m2["schneider"] and int(m2["dots"]) == 2,
		"7:0 is a Schneider: two dots, and the count stops at 0")
	expect(Rules.bummerl_apply(m2, win3) == m2, "a finished Bummerl changes no more")
	var m3: Dictionary = Rules.bummerl_apply(m, {"over": true, "winner": 1, "game_points": 1})
	for i in 3:
		m3 = Rules.bummerl_apply(m3, {"over": true, "winner": 0, "game_points": 2})
	expect(not m3["over"] and m3["scores"] == [1, 6], "1:6 goes on")
	m3 = Rules.bummerl_apply(m3, {"over": true, "winner": 0, "game_points": 1})
	expect(m3["over"] and not m3["schneider"] and int(m3["dots"]) == 1 and int(m3["hands"]) == 5, "one dot when the loser scored")
	expect(Rules.normalize(JSON.parse_string(JSON.stringify(m3))) == m3, "match survives JSON")


# ---------------------------------------------------------------- the second referee

class Ref:
	const VAL := {0: 2, 1: 3, 2: 4, 3: 10, 4: 11}
	var held: Array = [{}, {}]
	var stock: Array = []
	var up := -1
	var ts := 0
	var shut := false
	var shutter := -1
	var snap_p := 0
	var snap_t := 0
	var card_pts: Array = [0, 0]
	var pair_pts: Array = [0, 0]
	var n: Array = [0, 0]
	var lead_seat := 0
	var led := -1
	var done := false
	var win := -1
	var gp := 0
	var why := ""
	var manual: Array = [false, false]
	var tour := false
	var trick_count := 0
	var last_taker := -1

	func setup(pack: Array, dealer: int, man: Array, tournament: bool) -> void:
		var first := 1 - dealer
		for i in 11:
			if i == 6:
				up = pack[i]
			elif i <= 2 or i == 7 or i == 8:
				held[first][pack[i]] = true
			else:
				held[dealer][pack[i]] = true
		for i in range(11, 20):
			stock.append(pack[i])
		ts = up / 5
		lead_seat = first
		manual = man
		tour = tournament

	func total(s: int) -> int:
		return card_pts[s] + (pair_pts[s] if n[s] > 0 else 0)

	func mover() -> int:
		return lead_seat if led < 0 else 1 - lead_seat

	func bound() -> bool:
		return shut or (stock.is_empty() and up < 0)

	func takes(first: int, second: int) -> bool:
		if first / 5 == second / 5:
			return second % 5 > first % 5
		return second / 5 == ts

	func answers() -> Array:
		var mine: Array = held[mover()].keys()
		if not bound():
			return mine
		var tiers: Array = [[], [], []]
		for x: int in mine:
			if x / 5 == led / 5 and x % 5 > led % 5:
				tiers[0].append(x)
			if x / 5 == led / 5:
				tiers[1].append(x)
			if x / 5 == ts:
				tiers[2].append(x)
		for tier: Array in tiers:
			if tier.size() > 0:
				return tier
		return mine

	func options() -> Dictionary:
		var out := {}
		if done:
			return out
		var s := mover()
		if led >= 0:
			for x: int in answers():
				out["p%d" % x] = true
			return out
		for x: int in held[s]:
			out["p%d" % x] = true
		for su in 4:
			if held[s].has(su * 5 + 1) and held[s].has(su * 5 + 2):
				for x in [su * 5 + 1, su * 5 + 2]:
					out["m%d:%d" % [su, x]] = true
					if manual[s]:
						out["m%d:%d!" % [su, x]] = true
		if not shut and up >= 0 and stock.size() >= 1 and held[s].has(ts * 5):
			out["x"] = true
		if not shut and up >= 0 and stock.size() >= 2:
			out["c"] = true
		if manual[s] and trick_count > 0:
			out["k"] = true
		return out

	func grade(points: int, tricks: int) -> int:
		if tricks == 0:
			return 3
		return 2 if points <= 32 else 1

	func victory(s: int) -> void:
		var o := 1 - s
		done = true
		win = s
		if shut and shutter != s:
			gp = 3 if snap_t == 0 else 2
			why = "close_beaten"
		elif shut and not tour:
			gp = grade(snap_p, snap_t)
			why = "claim"
		else:
			gp = grade(total(o), n[o])
			why = "claim"

	func say_enough(s: int) -> void:
		if total(s) >= 66:
			victory(s)
			return
		var o := 1 - s
		done = true
		win = o
		why = "wrong_claim"
		var bare: bool = n[o] == 0
		if shut and shutter == s:
			bare = snap_t == 0
		gp = 3 if bare else 2

	func step(a: Dictionary) -> void:
		var s := mover()
		match a["type"]:
			"exchange":
				held[s].erase(ts * 5)
				held[s][up] = true
				up = ts * 5
			"close":
				shut = true
				shutter = s
				snap_p = total(1 - s)
				snap_t = n[1 - s]
			"claim":
				say_enough(s)
			"marriage":
				pair_pts[s] += 40 if int(a["suit"]) == ts else 20
				held[s].erase(int(a["card"]))
				led = int(a["card"])
				if a.get("claim", false):
					say_enough(s)
				elif not manual[s] and n[s] > 0 and total(s) >= 66:
					victory(s)
			"play":
				var x := int(a["card"])
				held[s].erase(x)
				if led < 0:
					led = x
					return
				var was_bound := bound()
				var w := s if takes(led, x) else lead_seat
				card_pts[w] += VAL[led % 5] + VAL[x % 5]
				n[w] += 1
				trick_count += 1
				last_taker = w
				led = -1
				lead_seat = w
				var empty: bool = held[0].is_empty() and held[1].is_empty()
				if total(w) >= 66 and not manual[w]:
					victory(w)
				elif empty:
					done = true
					if shut:
						win = 1 - shutter
						gp = 3 if snap_t == 0 else 2
						why = "close_failed"
					else:
						win = w
						gp = 1
						why = "last_trick"
				elif not was_bound:
					held[w][stock.pop_front()] = true
					if stock.is_empty():
						held[1 - w][up] = true
						up = -1
					else:
						held[1 - w][stock.pop_front()] = true


func _key(a: Dictionary) -> String:
	match a["type"]:
		"play":
			return "p%d" % a["card"]
		"marriage":
			return "m%d:%d%s" % [a["suit"], a["card"], "!" if a.get("claim", false) else ""]
		"exchange":
			return "x"
		"close":
			return "c"
		"claim":
			return "k"
	return "?"


func _chunk(index: int, count: int) -> Dictionary:
	var out := {"hands": 0, "actions": 0, "checks": 0, "fails": [], "reasons": {}, "gp": {}, "closed": 0,
		"marriages": 0, "exchanges": 0, "roundtrips": 0, "refused": 0}
	var fails: Array = out["fails"]
	var n_checks := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 660066 + index * 7919
	for h in count:
		var seed: int = (rng.randi() << 32) ^ rng.randi() ^ (rng.randi() << 11)
		var dealer: int = rng.randi() % 2
		var opts := {"auto_claim": [rng.randi() % 3 != 0, rng.randi() % 3 != 0], "tournament_close": rng.randi() % 4 == 0}
		var st: Dictionary = Rules.new_hand(seed, dealer, opts)
		var ref := Ref.new()
		ref.setup(Deal.shuffle(seed), dealer, [not opts["auto_claim"][0], not opts["auto_claim"][1]], opts["tournament_close"])
		var tag := "seed %d dealer %d" % [seed, dealer]
		var save_at: int = rng.randi() % 14
		var steps := 0
		var close_bias: int = rng.randi() % 100  # some hands close eagerly, most rarely
		while st["phase"] != "over":
			var legal: Array = Rules.legal_actions(st)
			var want: Dictionary = ref.options()
			n_checks += 4
			if legal.is_empty():
				fails.append("%s: no legal action in a live hand" % tag)
				break
			if int(st["turn"]) != ref.mover():
				fails.append("%s: turn %d, referee says %d" % [tag, st["turn"], ref.mover()])
				break
			var same := legal.size() == want.size()
			if same:
				for a: Dictionary in legal:
					if not want.has(_key(a)):
						same = false
			if not same:
				fails.append("%s step %d: legal %s, referee allows %s" % [tag, steps, str(legal), str(want.keys())])
				break
			# 20 cards, each once; points of the piles
			var seen := 0
			var count_cards := 0
			for pile: Array in [st["hands"][0], st["hands"][1], st["talon"], st["won"][0], st["won"][1]]:
				for x: int in pile:
					seen |= 1 << x
					count_cards += 1
			for x: int in [st["trump_card"], st["lead_card"]]:
				if x >= 0:
					seen |= 1 << x
					count_cards += 1
			if seen != 0xFFFFF or count_cards != 20:
				fails.append("%s step %d: cards not all there" % [tag, steps])
				break
			# pick: mostly not a hopeless claim, closing now and then
			var a: Dictionary = legal[rng.randi() % legal.size()]
			for tries in 6:
				var k := _key(a)
				var hopeless: bool = (k == "k" or k.ends_with("!")) and rng.randi() % 25 != 0
				var shy: bool = k == "c" and int(rng.randi() % 100) >= (60 if close_bias < 15 else 6)
				if not hopeless and not shy:
					break
				a = legal[rng.randi() % legal.size()]
			# something the rules forbid must be refused and change nothing
			if steps == save_at:
				var before: int = st.hash()
				for bad: Dictionary in [{"type": "play", "card": rng.randi() % 20}, {"type": "exchange"}, {"type": "close"},
						{"type": "claim"}, {"type": "marriage", "suit": rng.randi() % 4, "card": rng.randi() % 20},
						{"type": "marriage", "suit": rng.randi() % 4, "card": rng.randi() % 20, "claim": true}]:
					var bk := _key(bad)
					var res: Dictionary = Rules.apply(st, bad)
					n_checks += 1
					if bool(res["ok"]) != want.has(bk):
						fails.append("%s step %d: %s accepted=%s but referee says %s" % [tag, steps, str(bad), res["ok"], want.has(bk)])
					if not res["ok"] and (res["error"] == "" or not is_same(res["state"], st)):
						fails.append("%s: refusal without a code or with another state" % tag)
					out["refused"] += 0 if res["ok"] else 1
				n_checks += 1
				if st.hash() != before:
					fails.append("%s: apply changed the state it was given" % tag)
				# save and load in the middle of the hand, then go on from the loaded copy
				var loaded: Variant
				if h % 2 == 0:
					loaded = Rules.normalize(JSON.parse_string(JSON.stringify(st)))
				else:
					loaded = str_to_var(var_to_str(st))
				n_checks += 1
				if typeof(loaded) != TYPE_DICTIONARY or var_to_str(loaded) != var_to_str(st):
					fails.append("%s: save and load changed the state" % tag)
					break
				st = loaded
				out["roundtrips"] += 1
			var r: Dictionary = Rules.apply(st, a)
			if not r["ok"]:
				fails.append("%s: legal action refused: %s %s" % [tag, str(a), r["error"]])
				break
			match a["type"]:
				"marriage":
					out["marriages"] += 1
				"exchange":
					out["exchanges"] += 1
				"close":
					out["closed"] += 1
			var tricks_before: int = ref.trick_count
			ref.step(a)
			st = r["state"]
			steps += 1
			n_checks += 5
			if ref.trick_count != tricks_before:
				var won_by := -2
				for e: Dictionary in r["events"]:
					if e["type"] == "trick":
						won_by = e["winner"]
				if won_by != ref.last_taker:
					fails.append("%s: trick to %d, referee says %d" % [tag, won_by, ref.last_taker])
					break
			if Rules.score(st, 0) != ref.total(0) or Rules.score(st, 1) != ref.total(1):
				fails.append("%s: points %d:%d, referee %d:%d" % [tag, Rules.score(st, 0), Rules.score(st, 1), ref.total(0), ref.total(1)])
				break
			var pile_points := [0, 0]
			for s in 2:
				for x: int in st["won"][s]:
					pile_points[s] += Rules.points(x)
			if pile_points != st["trick_points"] or st["won"][0].size() != 2 * int(st["tricks"][0]) or st["won"][1].size() != 2 * int(st["tricks"][1]):
				fails.append("%s: trick points do not match the cards won" % tag)
				break
			if (st["phase"] == "over") != ref.done:
				fails.append("%s: over=%s, referee done=%s" % [tag, st["phase"], ref.done])
				break
			if steps > 40:
				fails.append("%s: hand does not end" % tag)
				break
		if st["phase"] == "over":
			var res: Dictionary = Rules.hand_result(st)
			n_checks += 4
			if int(res["winner"]) != ref.win or int(res["game_points"]) != ref.gp or res["reason"] != ref.why:
				fails.append("%s: result %s, referee %d %d %s" % [tag, str(res), ref.win, ref.gp, ref.why])
			if int(res["game_points"]) < 1 or int(res["game_points"]) > 3:
				fails.append("%s: game points %d" % [tag, res["game_points"]])
			if st["hands"][0].is_empty() and st["hands"][1].is_empty() and not st["closed"] \
					and int(st["trick_points"][0]) + int(st["trick_points"][1]) != 120:
				fails.append("%s: played out but not 120 points" % tag)
			if not Rules.legal_actions(st).is_empty():
				fails.append("%s: legal action after the end" % tag)
			out["reasons"][res["reason"]] = int(out["reasons"].get(res["reason"], 0)) + 1
			out["gp"][str(res["game_points"])] = int(out["gp"].get(str(res["game_points"]), 0)) + 1
		out["hands"] += 1
		out["actions"] += steps
		if fails.size() > 30:
			break
	out["checks"] = n_checks
	return out
