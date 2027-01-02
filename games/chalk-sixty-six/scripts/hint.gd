extends RefCounted
## The hint: what the strongest computer level would do from this seat's view, with one reason.
## Every reason is a plain fact about the position that this file has just worked out to be true
## (tests/test_hint.gd checks each kind against the full position). It never says "best move"
## unless the rest of the hand has been searched to the end with every card known.
##
## Hint.for_view(view) -> {"action": Dictionary, "reason_key": String, "reason_args": Dictionary}
##   view: of the seat to move. Not that seat's move: {"action": {}, "reason_key": "none", "reason_args": {}}
##   The reason keys, their English master sentences and their placeholders: docs/RULES-NOTES.md.
##   reason_args are ints: "card" and "suit" are card and suit numbers for the screens to name.

const AI = preload("res://scripts/ai.gd")
const Endgame = preload("res://scripts/endgame.gd")

const P: Array[int] = [2, 3, 4, 10, 11]
const KEYS: Array[String] = ["claim_66", "exchange", "close", "marriage_out", "marriage_waits", "marriage",
	"only_card", "exact_win", "exact_least_loss", "takes_and_out", "sure_trick", "cheapest_winner",
	"takes_trick", "cannot_win_lowest", "keeps_marriage", "highest_trump", "lowest_card", "only_of_suit",
	"highest_of_suit", "keeps_higher"]


static func for_view(view: Dictionary) -> Dictionary:
	if view["legal"].is_empty():
		return {"action": {}, "reason_key": "none", "reason_args": {}}
	var action: Dictionary = AI.choose(view, 3, 66 + int(view["trick_no"]))
	var k: Dictionary = AI.know(view)
	var why: Array = _reason(view, k, action)
	return {"action": action, "reason_key": why[0], "reason_args": why[1]}


static func _reason(view: Dictionary, k: Dictionary, action: Dictionary) -> Array:
	var me: int = k["me"]
	var trump: int = k["trump"]
	var hm: int = k["hm"]
	var counted: int = view["points"][me]
	match action["type"]:
		"claim":
			return ["claim_66", {"points": counted}]
		"exchange":
			return ["exchange", {"card": k["up"], "jack": trump * 5}]
		"close":
			return ["close", {"points": counted, "need": 66 - counted}]
		"marriage":
			var s: int = action["suit"]
			var value := 40 if s == trump else 20
			var total: int = int(k["my_p"]) + int(k["my_q"]) + value
			if int(k["my_t"]) == 0:
				return ["marriage_waits", {"suit": s, "value": value}]
			if total >= 66:
				return ["marriage_out", {"suit": s, "value": value, "total": total}]
			return ["marriage", {"suit": s, "value": value, "total": total}]
	var c: int = action["card"]
	var plays: Array = []
	for a: Dictionary in view["legal"]:
		if a["type"] == "play":
			plays.append(int(a["card"]))
	if plays.size() == 1:
		return ["only_card", {"card": c}]
	var lead: int = k["lead"]
	if bool(k["strict"]) and AI.count(k["unseen"]) == int(k["opp_n"]):
		# every card is known: the values are exact
		var e := Endgame.new()
		e.trump = trump
		e.tournament = bool(view["options"]["tournament_close"])
		e.snap_points = int(view["close_points"])
		e.snap_tricks = int(view["close_tricks"])
		# (the search gives the value of the best card only; the computer's card is that card)
		var values: Dictionary = AI.solve_world(e, view, k, k["unseen"], true)
		if values.has(c) and AI.best_of(values) == c:
			var v: int = values[c]
			if v > 0:
				return ["exact_win", {"card": c, "game_points": v}]
			if v < 0 and v > -9:
				return ["exact_least_loss", {"card": c, "game_points": -v}]
	if lead >= 0:
		var takes: bool = AI.wins(lead, c, trump)
		var trick_points: int = P[lead % 5] + P[c % 5]
		if takes:
			var total2: int = int(k["my_p"]) + int(k["my_q"]) + trick_points
			if total2 >= 66:
				return ["takes_and_out", {"card": c, "total": total2}]
			var cheapest := true
			for x: int in plays:
				if AI.wins(lead, x, trump) and P[x % 5] < P[c % 5]:
					cheapest = false
			if cheapest:
				return ["cheapest_winner", {"card": c, "points": trick_points}]
			return ["takes_trick", {"card": c, "points": trick_points}]
		var can_win := false
		var lowest := true
		for x: int in plays:
			if AI.wins(lead, x, trump):
				can_win = true
			if P[x % 5] < P[c % 5]:
				lowest = false
		if not can_win and lowest:
			return ["cannot_win_lowest", {"card": c}]
		for s2 in 4:
			var queen: int = s2 * 5 + 1
			if hm & (1 << queen) != 0 and hm & (2 << queen) != 0 and c != queen and c != queen + 1:
				return ["keeps_marriage", {"card": c, "suit": s2}]
	elif AI.is_master(k, c):
		return ["sure_trick", {"card": c}]
	var suit_mask := 31 << ((c / 5) * 5)
	var higher: bool = hm & suit_mask & ~((2 << c) - 1) != 0
	if c / 5 == trump and not higher and lead < 0:
		return ["highest_trump", {"card": c}]
	var low := true
	for x: int in plays:
		if P[x % 5] < P[c % 5]:
			low = false
	if low:
		return ["lowest_card", {"card": c}]
	if hm & suit_mask == 1 << c:
		return ["only_of_suit", {"card": c, "suit": c / 5}]
	if not higher:
		return ["highest_of_suit", {"card": c, "suit": c / 5}]
	return ["keeps_higher", {"card": c, "suit": c / 5}]
