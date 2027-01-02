extends SceneTree
## The hint says only true things. Positions come from hands played by a mix of the three levels
## and random moves, with counting on and off. For each hint the action must be legal and the
## reason is checked here against the FULL position (both hands), with checks written in this
## file and not taken from scripts/hint.gd. Every reason kind must turn up and hold every time.

const Rules = preload("res://scripts/rules.gd")
const SeatView = preload("res://scripts/seat_view.gd")
const AI = preload("res://scripts/ai.gd")
const Hint = preload("res://scripts/hint.gd")

const KINDS := ["claim_66", "exchange", "close", "marriage_out", "marriage_waits", "marriage",
	"only_card", "exact_win", "exact_least_loss", "takes_and_out", "sure_trick", "cheapest_winner",
	"takes_trick", "cannot_win_lowest", "keeps_marriage", "highest_trump", "lowest_card", "only_of_suit",
	"highest_of_suit", "keeps_higher"]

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
	expect(Hint.KEYS == KINDS, "the list of reason kinds here and in hint.gd is the same")
	var hands: int = int(OS.get_environment("C66_HINT_HANDS")) if OS.get_environment("C66_HINT_HANDS") != "" else 6000
	var threads: int = clampi(OS.get_processor_count(), 1, 8)
	if OS.get_environment("C66_THREADS") != "":
		threads = maxi(1, int(OS.get_environment("C66_THREADS")))
	var pool: Array = []
	var per := int(ceil(float(hands) / threads))
	for i in threads:
		var th := Thread.new()
		th.start(_chunk.bind(i, mini(per, hands - i * per)))
		pool.append(th)
	var seen := {}
	var wrong := {}
	var hints := 0
	var slow := 0
	for th: Thread in pool:
		var r: Dictionary = th.wait_to_finish()
		hints += r["hints"]
		slow = maxi(slow, r["slow"])
		for key in r["seen"]:
			seen[key] = int(seen.get(key, 0)) + int(r["seen"][key])
		for key in r["wrong"]:
			wrong[key] = int(wrong.get(key, 0)) + int(r["wrong"][key])
		for msg in r["fails"]:
			expect(false, msg)
	checks += hints
	for kind in KINDS:
		expect(int(seen.get(kind, 0)) >= 20, "reason %s turned up %d times, at least 20 wanted" % [kind, seen.get(kind, 0)])
		expect(int(wrong.get(kind, 0)) == 0, "reason %s was false %d times of %d" % [kind, wrong.get(kind, 0), seen.get(kind, 0)])
		print("%-18s %7d hints, false %d" % [kind, seen.get(kind, 0), wrong.get(kind, 0)])
	for key in seen:
		expect(KINDS.has(key), "unknown reason kind " + str(key))
	var idle: Dictionary = Hint.for_view(SeatView.of(Rules.new_hand(1, 0, {}), 0))
	expect(idle == {"action": {}, "reason_key": "none", "reason_args": {}}, "no hint when it is not that seat's move")
	print("hints checked: %d over %d hands; longest hint %.1f ms" % [hints, hands, slow / 1000.0])
	print("checks=%d failures=%d seconds=%.1f" % [checks, failures, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


## Best result for `seat` by search through the rules, with cut-offs.
func _search(st: Dictionary, seat: int, alpha: int, beta: int) -> int:
	if st["phase"] == "over":
		var res: Dictionary = st["result"]
		return int(res["game_points"]) if int(res["winner"]) == seat else -int(res["game_points"])
	var mine: bool = int(st["turn"]) == seat
	var best := -9 if mine else 9
	for a: Dictionary in Rules.legal_actions(st):
		var v := _search(Rules.apply(st, a)["state"], seat, alpha, beta)
		if mine:
			best = maxi(best, v)
			alpha = maxi(alpha, v)
		else:
			best = mini(best, v)
			beta = mini(beta, v)
		if alpha >= beta:
			break
	return best


func _pts(card: int) -> int:
	return [2, 3, 4, 10, 11][card % 5]


## Is the reason true of this position? Written from the sentences in docs/RULES-NOTES.md.
func _true(st: Dictionary, seat: int, h: Dictionary) -> bool:
	var a: Dictionary = h["action"]
	var args: Dictionary = h["reason_args"]
	var hand: Array = st["hands"][seat]
	var other: Array = st["hands"][1 - seat]
	var trump: int = st["trump_suit"]
	var lead: int = st["lead_card"]
	var after: Dictionary = Rules.apply(st, a)["state"]
	var plays: Array = []
	for x: Dictionary in Rules.legal_actions(st):
		if x["type"] == "play":
			plays.append(int(x["card"]))
	var card: int = a.get("card", -1)
	if args.has("card") and a["type"] != "exchange" and int(args["card"]) != card:
		return false
	match h["reason_key"]:
		"claim_66":
			return a["type"] == "claim" and Rules.score(st, seat) >= 66 and int(args["points"]) == Rules.score(st, seat) \
				and int(after["result"]["winner"]) == seat
		"exchange":
			return a["type"] == "exchange" and int(args["card"]) == int(st["trump_card"]) and int(args["jack"]) == trump * 5 \
				and hand.has(trump * 5) and after["hands"][seat].has(int(args["card"]))
		"close":
			return a["type"] == "close" and int(args["points"]) == Rules.score(st, seat) \
				and int(args["need"]) == 66 - Rules.score(st, seat) and int(args["need"]) > 0
		"marriage_out", "marriage_waits", "marriage":
			if a["type"] != "marriage" or int(args["suit"]) != int(a["suit"]):
				return false
			var s: int = args["suit"]
			if not hand.has(s * 5 + 1) or not hand.has(s * 5 + 2) or int(args["value"]) != (40 if s == trump else 20):
				return false
			if h["reason_key"] == "marriage_waits":
				return int(st["tricks"][seat]) == 0 and Rules.score(after, seat) == 0 and after["phase"] != "over"
			if int(args["total"]) != Rules.score(after, seat) or int(st["tricks"][seat]) == 0:
				return false
			if h["reason_key"] == "marriage_out":
				return int(args["total"]) >= 66 and after["phase"] == "over" and int(after["result"]["winner"]) == seat
			return int(args["total"]) < 66 and after["phase"] != "over"
		"only_card":
			return plays.size() == 1 and plays[0] == card
		"exact_win":
			return Rules.talon_count(st) == 0 and int(args["game_points"]) > 0 and _search(after, seat, -9, 9) >= int(args["game_points"])
		"exact_least_loss":
			var got := _search(after, seat, -9, 9)
			return Rules.talon_count(st) == 0 and got == -int(args["game_points"]) and got < 0 and _search(st, seat, -9, 9) == got
		"takes_and_out":
			if lead < 0 or not Rules.beats(lead, card, trump) or int(args["total"]) != Rules.score(after, seat) or int(args["total"]) < 66:
				return false
			if after["phase"] == "over":
				return int(after["result"]["winner"]) == seat
			# counting off: the hand goes on, and this seat is on lead and may claim rightly
			var claimed: Dictionary = Rules.apply(after, {"type": "claim"})
			return not bool(st["options"]["auto_claim"][seat]) and claimed["ok"] and int(claimed["state"]["result"]["winner"]) == seat
		"sure_trick":
			if lead >= 0:
				return false
			for x: int in other:
				if Rules.beats(card, x, trump):
					return false
			return true
		"cheapest_winner", "takes_trick":
			if lead < 0 or not Rules.beats(lead, card, trump) or int(args["points"]) != _pts(lead) + _pts(card):
				return false
			if h["reason_key"] == "cheapest_winner":
				for x: int in plays:
					if Rules.beats(lead, x, trump) and _pts(x) < _pts(card):
						return false
			return true
		"cannot_win_lowest":
			if lead < 0:
				return false
			for x: int in plays:
				if Rules.beats(lead, x, trump) or _pts(x) < _pts(card):
					return false
			return true
		"keeps_marriage":
			var s2: int = args["suit"]
			return lead >= 0 and hand.has(s2 * 5 + 1) and hand.has(s2 * 5 + 2) and card != s2 * 5 + 1 and card != s2 * 5 + 2
		"highest_trump":
			if card / 5 != trump or lead >= 0:
				return false
			for x: int in hand:
				if x / 5 == trump and x > card:
					return false
			return true
		"lowest_card":
			for x: int in plays:
				if _pts(x) < _pts(card):
					return false
			return true
		"only_of_suit", "highest_of_suit", "keeps_higher":
			if int(args["suit"]) != card / 5:
				return false
			var same := 0
			var above := 0
			for x: int in hand:
				if x / 5 == card / 5:
					same += 1
					if x > card:
						above += 1
			if h["reason_key"] == "only_of_suit":
				return same == 1
			if h["reason_key"] == "highest_of_suit":
				return same > 1 and above == 0
			return above > 0
	return false


func _chunk(index: int, count: int) -> Dictionary:
	var out := {"hints": 0, "seen": {}, "wrong": {}, "fails": [], "slow": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337 + index * 101
	for n in count:
		var st: Dictionary = Rules.new_hand((rng.randi() << 32) ^ rng.randi(), n % 2,
			{"auto_claim": [rng.randi() % 2 == 0, rng.randi() % 2 == 0], "tournament_close": rng.randi() % 5 == 0})
		var style: int = rng.randi() % 4  # who plays this hand: hints only, or hints mixed with levels and random moves
		while st["phase"] != "over":
			var seat: int = st["turn"]
			var view: Dictionary = SeatView.of(st, seat)
			var t := Time.get_ticks_usec()
			var h: Dictionary = Hint.for_view(view)
			out["slow"] = maxi(out["slow"], Time.get_ticks_usec() - t)
			out["hints"] += 1
			var key: String = h["reason_key"]
			out["seen"][key] = int(out["seen"].get(key, 0)) + 1
			var legal: Array = Rules.legal_actions(st)
			if not Rules.apply(st, h["action"])["ok"]:
				out["fails"].append("hint is not a legal action: %s (seed %s)" % [str(h), st["seed"]])
				break
			if not _true(st, seat, h):
				out["wrong"][key] = int(out["wrong"].get(key, 0)) + 1
				if out["fails"].size() < 8:
					out["fails"].append("false reason %s %s for %s; hand %s, lead %d, trump %d, seed %s, trick %d" % [key, str(h["reason_args"]),
						str(h["action"]), str(st["hands"][seat]), st["lead_card"], st["trump_suit"], st["seed"], st["trick_no"]])
			var pick: Dictionary = h["action"]
			var dice: int = rng.randi() % 10
			if style == 1 and dice < 5:
				pick = AI.choose(view, 2, n)
			elif style == 2 and dice < 4:
				pick = legal[rng.randi() % legal.size()]
			elif style == 3 and dice < 6:
				pick = AI.choose(view, 1, rng.randi())
			# a random claim would nearly always just end the hand: keep those rare
			if (pick["type"] == "claim" or pick.get("claim", false)) and pick != h["action"] and rng.randi() % 20 != 0:
				pick = h["action"]
			st = Rules.apply(st, pick)["state"]
	return out
