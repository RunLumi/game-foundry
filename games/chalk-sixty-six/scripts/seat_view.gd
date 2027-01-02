extends RefCounted
## What one seat may know. The computer player and the hint get this and nothing else.
##
## SeatView.of(state, seat) -> Dictionary with exactly these keys (lists of two are [seat 0, seat 1]):
##   "v": 1  "seat"  "dealer"  "options"  "phase"  "turn"  "leader"  "lead_card"  "trick_no"
##   "hand": Array            this seat's cards
##   "opp_count": int         how many cards the other seat holds
##   "opp_shown": Array       cards the other seat holds and has shown (marriage partner, the
##                            face-up card it took for the jack or drew last)
##   "my_shown": Array        the same the other way round
##   "trump_suit"  "trump_card" (-1 once drawn; after closing still the card that lies face down,
##                            which both saw)  "talon_count"  "strict": bool
##   "closed"  "closer"  "close_points"  "close_tricks"
##   "tricks"  "trick_points"  "marriage_points"  "points": counted points [seat 0, seat 1]
##   "marriages"  "won"  "log"      as in the state: all of it was played face up
##   "exchanged_by"  "trump_taken_by"
##   "legal": Array           the legal actions if it is this seat's move, else []
##   "result": Dictionary     {} until the hand is over
## It never holds the pack, the seed, the talon's order or the other hand.

const Rules = preload("res://scripts/rules.gd")


static func of(state: Dictionary, seat: int) -> Dictionary:
	var opp := 1 - seat
	return {
		"v": 1, "seat": seat, "dealer": state["dealer"], "options": state["options"].duplicate(true),
		"phase": state["phase"], "turn": state["turn"], "leader": state["leader"],
		"lead_card": state["lead_card"], "trick_no": state["trick_no"],
		"hand": state["hands"][seat].duplicate(), "opp_count": state["hands"][opp].size(),
		"opp_shown": state["shown"][opp].duplicate(), "my_shown": state["shown"][seat].duplicate(),
		"trump_suit": state["trump_suit"], "trump_card": state["trump_card"],
		"talon_count": Rules.talon_count(state), "strict": Rules.is_strict(state),
		"closed": state["closed"], "closer": state["closer"],
		"close_points": state["close_points"], "close_tricks": state["close_tricks"],
		"tricks": state["tricks"].duplicate(), "trick_points": state["trick_points"].duplicate(),
		"marriage_points": state["marriage_points"].duplicate(),
		"points": [Rules.score(state, 0), Rules.score(state, 1)],
		"marriages": state["marriages"].duplicate(true), "won": state["won"].duplicate(true),
		"log": state["log"].duplicate(true),
		"exchanged_by": state["exchanged_by"], "trump_taken_by": state["trump_taken_by"],
		"legal": Rules.legal_actions(state) if int(state["turn"]) == seat else [],
		"result": state["result"].duplicate(true),
	}
