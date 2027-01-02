extends RefCounted
## API
##
## Austrian Schnapsen for two, pure rules. No scene, no autoload, no file access. Everything is a
## static function on plain values. Sources and rule choices: docs/RULES-NOTES.md.
##
## Preload (no class_name is registered, so that a scratch project needs no class cache):
##   const Rules = preload("res://scripts/rules.gd")       const Deal = preload("res://scripts/deal.gd")
##   const SeatView = preload("res://scripts/seat_view.gd") const AI = preload("res://scripts/ai.gd")
##   const Hint = preload("res://scripts/hint.gd")          const Tally = preload("res://scripts/tally.gd")
##
## CARDS  int 0..19 = suit * 5 + rank. rank 0..4 = J Q K 10 A (low to high). suit 0..3 (the screens
##   choose which suit symbol each number gets). Card points: J 2, Q 3, K 4, ten 10, A 11.
##   Rules.suit(c) -> int    Rules.rank(c) -> int    Rules.points(c) -> int    Rules.card(suit, rank) -> int
##   Rules.RANK_J .. RANK_A = 0..4.   Seats are 0 and 1 (the screens decide which one is the person).
##
## Rules.default_options() -> {"auto_claim": [true, true], "tournament_close": false}
##   auto_claim[seat] true: the engine ends the hand for that seat the moment it has 66 at a point
##     where it may go out ("Count my points for me"). false: that seat must send "claim" itself
##     (or a marriage with "claim": true) and a wrong claim loses the hand.
##     Advice: person = the switch, computer = false (AI.choose then sends the claim itself, so the
##     screens get a "claim" event to show; it never claims wrongly).
##   tournament_close true: when the closer wins, the loser's points and tricks at the END of the
##     hand decide 1/2/3 (tournament rule). false (default): those at the moment of closing.
##
## Rules.new_hand(seed: int, dealer: int, options: Dictionary = {}) -> Dictionary      the hand state
##   The seed is the only thing that decides the cards: pack = Deal.shuffle(seed). Take the seed
##   from Deal.os_seed() when a hand starts and save the state before showing a card.
##   STATE KEYS (all ints, bools, strings, arrays, dictionaries with string keys):
##     "v": 1                      "seed": String (decimal; a string so JSON cannot round it)
##     "dealer": int               "options": Dictionary (as above, completed with defaults)
##     "pack": Array[20]           the shuffled order, never changed after new_hand
##     "hands": [Array, Array]     cards held by seat 0 and seat 1
##     "talon": Array              face-down cards still to draw, next card first (9 at the start)
##     "trump_suit": int           "trump_card": int   the face-up card under the talon (still that
##                                 card, lying face down, after closing); -1 once somebody drew it
##     "closed": bool  "closer": int (-1)  "close_points": int  "close_tricks": int
##                                 the closer's OPPONENT's counted points and tricks when it closed
##     "phase": "lead" | "follow" | "over"     "turn": int  whose move it is (-1 when over)
##     "leader": int  who leads or led this trick      "lead_card": int (-1 in phase "lead")
##     "trick_no": int             number of finished tricks
##     "tricks": [int, int]        tricks won          "trick_points": [int, int]  card points won
##     "marriage_points": [int, int]  shown marriages; they count only once that seat has a trick
##     "marriages": Array of {"seat", "suit", "value", "trick_no"}
##     "won": [Array, Array]       cards won           "shown": [Array, Array]  cards in a hand that
##                                 the other seat has seen (marriage partner, trump card taken for the jack)
##     "log": Array of {"leader", "lead", "reply", "winner", "strict": bool}   finished tricks
##     "draws": Array of int       who drew talon card 1, 2, ... (pack places 12..20 in order)
##     "trump_taken_by": int (-1)  who drew the face-up card at the end
##     "exchanged_by": int (-1)    who swapped the trump jack for the face-up card
##     "result": {} or, when over, the hand_result dictionary
##   Rules.talon_count(state) -> int   cards left to draw, face-up card included (10, 8, .. 2, 0)
##   Rules.score(state, seat) -> int   counted points: trick points, plus marriages if tricks > 0
##   Rules.is_over(state) -> bool      Rules.is_strict(state) -> bool (must follow suit and beat)
##
## Rules.legal_actions(state) -> Array of action Dictionaries for state["turn"] ([] when over)
##   {"type": "play", "card": c}
##   {"type": "marriage", "suit": s, "card": c}      c = the king or queen of s that is led (either)
##   {"type": "marriage", "suit": s, "card": c, "claim": true}   show, lead and go out in one; only
##                                                   listed for a seat whose auto_claim is false
##   {"type": "exchange"}   trump jack for the face-up card: on lead, talon open, talon_count >= 2
##   {"type": "close"}      on lead, talon open, talon_count >= 4 (two face-down cards or more)
##   {"type": "claim"}      only for a seat whose auto_claim is false, on lead, from the second
##                          trick on (the leader then has just won a trick)
##   Extra keys in an action are ignored; "claim": false is the same as no "claim".
##
## Rules.apply(state, action) -> {"ok": bool, "error": String, "state": Dictionary, "events": Array}
##   ok: "state" is a NEW dictionary, "error" is "". Refused: "state" is the same object that was
##   passed in, untouched, "events" is [], and "error" is one of
##     "hand_over"  "bad_action" (not a dictionary, unknown type, missing field)
##     "not_in_hand"  "must_follow" (strict play: another card is required)
##     "no_marriage" (not on lead, or king and queen not both held, or card is not one of them)
##     "no_exchange"  "no_close"  "no_claim"
##   EVENTS, in the order to animate them:
##     {"type": "exchange", "seat", "jack": c, "took": c}
##     {"type": "close", "seat"}
##     {"type": "marriage", "seat", "suit", "value": 20 | 40, "counted": bool}
##     {"type": "play", "seat", "card"}
##     {"type": "trick", "winner", "leader", "cards": [lead, reply], "points"}
##     {"type": "marriage_counted", "seat", "value"}   earlier marriage points start to count
##     {"type": "draw", "seat", "card", "from": "talon" | "trump"}   two per trick while drawing.
##         CAREFUL: the card of the other seat's draw is hidden knowledge; show its back.
##     {"type": "talon_empty"}
##     {"type": "claim", "seat", "points", "ok": bool, "auto": bool}
##     {"type": "hand_over", "winner", "game_points", "reason", "points": [p0, p1], "tricks": [t0, t1]}
##   reason: "claim" (went out with 66) | "wrong_claim" | "last_trick" (talon used up, nobody went
##     out: last trick wins 1, whatever the card points) | "close_failed" (the cards ran out and
##     the closer had not gone out) |
##     "close_beaten" (the closer's opponent went out first)
##
## Rules.hand_result(state) -> {"over": bool, "winner": int (-1), "game_points": int, "reason": String,
##     "points": [p0, p1], "tricks": [t0, t1], "closer": int}
## Rules.new_match(first_dealer: int) -> {"scores": [7, 7], "dealer": int, "hands": 0, "over": false,
##     "winner": -1, "dots": 0, "schneider": false}
## Rules.bummerl_apply(match, result) -> new match: winner's score minus game points (not under 0),
##     "hands" + 1, "dealer" flipped. At 0: "over" true, "winner", "schneider" = loser still on 7,
##     "dots" = Bummerl dots the LOSER gets (1, or 2 for a Schneider). An unfinished result changes nothing.
## Rules.normalize(value) -> value with every whole float turned into an int. Call it on a state or
##     match read back from JSON (JSON has no ints). var_to_str / str_to_var need no such call.
##
## Deal.shuffle(seed: int) -> Array[20]      pure. Deal.os_seed() -> int (the only impure function:
##     8 bytes from the operating system's random source).
## Deal.fingerprint(seed: int, pack: Array) -> String   8 hex characters: the start of SHA-256 over
##     "<seed>:<20 card numbers joined by commas>". Pure. The screens show it before the first card.
## Deal.layout(pack, dealer) -> {"hands": [Array, Array], "trump_card": int, "talon": Array}
## Deal.report(state) -> Array of 20 {"pos": 1..20, "card", "dest": "first3" | "trump" | "next2" |
##     "talon", "seat": int (who got it; -1 = nobody, it stayed in the talon), "how": "deal" |
##     "draw" | "exchange" | "last" | "stayed"}   "Open the pack", in pack order. Place 7 also has
##     "exchanged": bool and then "jack_taken_by": who drew the jack that lay there instead (-1 nobody).
## SeatView.of(state, seat) -> Dictionary    only what that seat may know; keys listed in seat_view.gd
## AI.choose(view, level: int 1..3, rng_seed: int) -> action   (view must be of the seat to move)
## Hint.for_view(view) -> {"action", "reason_key": String, "reason_args": Dictionary}  keys: RULES-NOTES.md
## Tally.empty() / Tally.add_hand(tally, pack, dealer) -> tally / Tally.mean_points(tally, seat) -> float

const Deal = preload("res://scripts/deal.gd")

const RANK_J := 0
const RANK_Q := 1
const RANK_K := 2
const RANK_TEN := 3
const RANK_A := 4
const POINTS: Array[int] = [2, 3, 4, 10, 11]
const TARGET := 66


static func suit(c: int) -> int:
	return c / 5


static func rank(c: int) -> int:
	return c % 5


static func points(c: int) -> int:
	return POINTS[c % 5]


static func card(s: int, r: int) -> int:
	return s * 5 + r


static func default_options() -> Dictionary:
	return {"auto_claim": [true, true], "tournament_close": false}


static func new_hand(seed: int, dealer: int, options: Dictionary = {}) -> Dictionary:
	var opts := default_options()
	if options.has("auto_claim") and options["auto_claim"] is Array and options["auto_claim"].size() == 2:
		opts["auto_claim"] = [bool(options["auto_claim"][0]), bool(options["auto_claim"][1])]
	if options.has("tournament_close"):
		opts["tournament_close"] = bool(options["tournament_close"])
	var pack: Array = Deal.shuffle(seed)
	var laid: Dictionary = Deal.layout(pack, dealer)
	var forehand := 1 - dealer
	return {
		"v": 1, "seed": str(seed), "dealer": dealer, "options": opts,
		"pack": pack, "hands": laid["hands"], "talon": laid["talon"],
		"trump_suit": int(laid["trump_card"]) / 5, "trump_card": laid["trump_card"],
		"closed": false, "closer": -1, "close_points": 0, "close_tricks": 0,
		"phase": "lead", "turn": forehand, "leader": forehand, "lead_card": -1, "trick_no": 0,
		"tricks": [0, 0], "trick_points": [0, 0], "marriage_points": [0, 0], "marriages": [],
		"won": [[], []], "shown": [[], []], "log": [], "draws": [],
		"trump_taken_by": -1, "exchanged_by": -1, "result": {},
	}


static func talon_count(state: Dictionary) -> int:
	return state["talon"].size() + (1 if int(state["trump_card"]) >= 0 else 0)


static func score(state: Dictionary, seat: int) -> int:
	var p: int = state["trick_points"][seat]
	if int(state["tricks"][seat]) > 0:
		p += int(state["marriage_points"][seat])
	return p


static func is_over(state: Dictionary) -> bool:
	return state["phase"] == "over"


static func is_strict(state: Dictionary) -> bool:
	return bool(state["closed"]) or talon_count(state) == 0


## Does `reply` take the trick from `lead`?
static func beats(lead: int, reply: int, trump: int) -> bool:
	if reply / 5 == lead / 5:
		return reply > lead
	return reply / 5 == trump


## The cards of `hand` that may answer `lead` under follow-and-beat.
static func strict_replies(hand: Array, lead: int, trump: int) -> Array:
	var same: Array = []
	var higher: Array = []
	var trumps: Array = []
	for c: int in hand:
		if c / 5 == lead / 5:
			same.append(c)
			if c > lead:
				higher.append(c)
		elif c / 5 == trump:
			trumps.append(c)
	if not higher.is_empty():
		return higher
	if not same.is_empty():
		return same
	if not trumps.is_empty():
		return trumps
	return hand.duplicate()


static func can_exchange(state: Dictionary) -> bool:
	if state["phase"] != "lead" or bool(state["closed"]):
		return false
	if int(state["trump_card"]) < 0 or state["talon"].is_empty():
		return false
	return state["hands"][int(state["turn"])].has(int(state["trump_suit"]) * 5 + RANK_J)


static func can_close(state: Dictionary) -> bool:
	return state["phase"] == "lead" and not bool(state["closed"]) \
		and int(state["trump_card"]) >= 0 and state["talon"].size() >= 2


static func legal_actions(state: Dictionary) -> Array:
	var out: Array = []
	if state["phase"] == "over":
		return out
	var seat: int = state["turn"]
	var hand: Array = state["hands"][seat]
	if state["phase"] == "follow":
		var allowed: Array = hand
		if is_strict(state):
			allowed = strict_replies(hand, int(state["lead_card"]), int(state["trump_suit"]))
		for c: int in allowed:
			out.append({"type": "play", "card": c})
		return out
	var manual: bool = not bool(state["options"]["auto_claim"][seat])
	if manual and int(state["trick_no"]) > 0:
		out.append({"type": "claim"})
	if can_exchange(state):
		out.append({"type": "exchange"})
	if can_close(state):
		out.append({"type": "close"})
	for s in 4:
		if hand.has(s * 5 + RANK_Q) and hand.has(s * 5 + RANK_K):
			for c: int in [s * 5 + RANK_Q, s * 5 + RANK_K]:
				out.append({"type": "marriage", "suit": s, "card": c})
				if manual:
					out.append({"type": "marriage", "suit": s, "card": c, "claim": true})
	for c: int in hand:
		out.append({"type": "play", "card": c})
	return out


static func _refuse(state: Dictionary, code: String) -> Dictionary:
	return {"ok": false, "error": code, "state": state, "events": []}


static func _is_int(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and float(v) == floorf(float(v)))


static func apply(state: Dictionary, action: Variant) -> Dictionary:
	if state["phase"] == "over":
		return _refuse(state, "hand_over")
	if typeof(action) != TYPE_DICTIONARY or typeof(action.get("type")) != TYPE_STRING:
		return _refuse(state, "bad_action")
	var kind: String = action["type"]
	var seat: int = state["turn"]
	var on_lead: bool = state["phase"] == "lead"
	var hand: Array = state["hands"][seat]
	var trump: int = state["trump_suit"]
	var manual: bool = not bool(state["options"]["auto_claim"][seat])
	var c := -1
	match kind:
		"play", "marriage":
			if not _is_int(action.get("card")):
				return _refuse(state, "bad_action")
			c = int(action["card"])
			if kind == "marriage":
				if not _is_int(action.get("suit")):
					return _refuse(state, "bad_action")
				var ms := int(action["suit"])
				if not on_lead or ms < 0 or ms > 3 or not hand.has(ms * 5 + RANK_Q) \
						or not hand.has(ms * 5 + RANK_K) or (c != ms * 5 + RANK_Q and c != ms * 5 + RANK_K):
					return _refuse(state, "no_marriage")
				if bool(action.get("claim", false)) and not manual:
					return _refuse(state, "no_claim")
			if not hand.has(c):
				return _refuse(state, "not_in_hand")
			if not on_lead and is_strict(state) \
					and not strict_replies(hand, int(state["lead_card"]), trump).has(c):
				return _refuse(state, "must_follow")
		"exchange":
			if not can_exchange(state):
				return _refuse(state, "no_exchange")
		"close":
			if not can_close(state):
				return _refuse(state, "no_close")
		"claim":
			if not on_lead or not manual or int(state["trick_no"]) == 0:
				return _refuse(state, "no_claim")
		_:
			return _refuse(state, "bad_action")

	var st: Dictionary = state.duplicate(true)
	var ev: Array = []
	hand = st["hands"][seat]
	var other := 1 - seat
	match kind:
		"exchange":
			var jack := trump * 5 + RANK_J
			var took: int = st["trump_card"]
			hand[hand.find(jack)] = took
			st["trump_card"] = jack
			st["shown"][seat].append(took)
			st["exchanged_by"] = seat
			ev.append({"type": "exchange", "seat": seat, "jack": jack, "took": took})
		"close":
			st["closed"] = true
			st["closer"] = seat
			st["close_points"] = score(st, other)
			st["close_tricks"] = st["tricks"][other]
			ev.append({"type": "close", "seat": seat})
		"claim":
			_claim(st, ev, seat, false)
		"marriage":
			var ms2 := int(action["suit"])
			var value := 40 if ms2 == trump else 20
			st["marriage_points"][seat] += value
			st["marriages"].append({"seat": seat, "suit": ms2, "value": value, "trick_no": st["trick_no"]})
			var partner := ms2 * 5 + RANK_Q if c == ms2 * 5 + RANK_K else ms2 * 5 + RANK_K
			if not st["shown"][seat].has(partner):
				st["shown"][seat].append(partner)
			ev.append({"type": "marriage", "seat": seat, "suit": ms2, "value": value,
				"counted": int(st["tricks"][seat]) > 0})
			_lead(st, ev, seat, c)
			if bool(action.get("claim", false)):
				_claim(st, ev, seat, false)
			elif not manual and int(st["tricks"][seat]) > 0 and score(st, seat) >= TARGET:
				_claim(st, ev, seat, true)
		"play":
			if on_lead:
				_lead(st, ev, seat, c)
			else:
				_reply(st, ev, seat, c)
	return {"ok": true, "error": "", "state": st, "events": ev}


static func _lead(st: Dictionary, ev: Array, seat: int, c: int) -> void:
	st["hands"][seat].erase(c)
	st["shown"][seat].erase(c)
	st["lead_card"] = c
	st["phase"] = "follow"
	st["turn"] = 1 - seat
	ev.append({"type": "play", "seat": seat, "card": c})


static func _reply(st: Dictionary, ev: Array, seat: int, c: int) -> void:
	var leader: int = st["leader"]
	var lead: int = st["lead_card"]
	var strict := is_strict(st)
	st["hands"][seat].erase(c)
	st["shown"][seat].erase(c)
	ev.append({"type": "play", "seat": seat, "card": c})
	var w: int = seat if beats(lead, c, int(st["trump_suit"])) else leader
	var pts: int = POINTS[lead % 5] + POINTS[c % 5]
	var first_trick: bool = int(st["tricks"][w]) == 0
	st["tricks"][w] += 1
	st["trick_points"][w] += pts
	st["won"][w].append(lead)
	st["won"][w].append(c)
	st["log"].append({"leader": leader, "lead": lead, "reply": c, "winner": w, "strict": strict})
	st["trick_no"] += 1
	st["lead_card"] = -1
	ev.append({"type": "trick", "winner": w, "leader": leader, "cards": [lead, c], "points": pts})
	if first_trick and int(st["marriage_points"][w]) > 0:
		ev.append({"type": "marriage_counted", "seat": w, "value": st["marriage_points"][w]})
	var last: bool = st["hands"][0].is_empty() and st["hands"][1].is_empty()
	# 66 ends the hand by itself only for a seat whose points the engine counts. A seat that counts
	# for itself must say so on lead; after the last trick nobody can say anything any more, so an
	# unsaid 66 is worth nothing (pagat: the last trick wins one game point; a closer who has not
	# gone out has failed). docs/RULES-NOTES.md, 2027-01-02.
	if score(st, w) >= TARGET and bool(st["options"]["auto_claim"][w]):
		_claim(st, ev, w, true)
		return
	if last:
		if bool(st["closed"]):
			var opp: int = 1 - int(st["closer"])
			_finish(st, ev, opp, 3 if int(st["close_tricks"]) == 0 else 2, "close_failed")
		else:
			_finish(st, ev, w, 1, "last_trick")
		return
	if not strict:
		var l := 1 - w
		var top: int = st["talon"].pop_front()
		st["hands"][w].append(top)
		st["draws"].append(w)
		ev.append({"type": "draw", "seat": w, "card": top, "from": "talon"})
		if st["talon"].is_empty():
			var up: int = st["trump_card"]
			st["hands"][l].append(up)
			st["shown"][l].append(up)
			st["trump_card"] = -1
			st["trump_taken_by"] = l
			ev.append({"type": "draw", "seat": l, "card": up, "from": "trump"})
			ev.append({"type": "talon_empty"})
		else:
			var nxt: int = st["talon"].pop_front()
			st["hands"][l].append(nxt)
			st["draws"].append(l)
			ev.append({"type": "draw", "seat": l, "card": nxt, "from": "talon"})
	st["phase"] = "lead"
	st["leader"] = w
	st["turn"] = w


static func _claim(st: Dictionary, ev: Array, seat: int, auto: bool) -> void:
	var other := 1 - seat
	var p := score(st, seat)
	var ok := p >= TARGET
	ev.append({"type": "claim", "seat": seat, "points": p, "ok": ok, "auto": auto})
	var closed: bool = st["closed"]
	var closer: int = st["closer"]
	if not ok:
		var none: bool = int(st["tricks"][other]) == 0
		if closed and closer == seat:
			none = int(st["close_tricks"]) == 0
		_finish(st, ev, other, 3 if none else 2, "wrong_claim")
		return
	if closed and closer != seat:
		_finish(st, ev, seat, 3 if int(st["close_tricks"]) == 0 else 2, "close_beaten")
		return
	var lp := score(st, other)
	var lt: int = st["tricks"][other]
	if closed and not bool(st["options"]["tournament_close"]):
		lp = st["close_points"]
		lt = st["close_tricks"]
	_finish(st, ev, seat, 3 if lt == 0 else (2 if lp < 33 else 1), "claim")


static func _finish(st: Dictionary, ev: Array, winner: int, game_points: int, reason: String) -> void:
	st["phase"] = "over"
	st["turn"] = -1
	st["result"] = {
		"over": true, "winner": winner, "game_points": game_points, "reason": reason,
		"points": [score(st, 0), score(st, 1)], "tricks": st["tricks"].duplicate(),
		"closer": st["closer"],
	}
	ev.append({"type": "hand_over", "winner": winner, "game_points": game_points, "reason": reason,
		"points": [score(st, 0), score(st, 1)], "tricks": st["tricks"].duplicate()})


static func hand_result(state: Dictionary) -> Dictionary:
	if state["phase"] == "over":
		return state["result"].duplicate(true)
	return {"over": false, "winner": -1, "game_points": 0, "reason": "",
		"points": [score(state, 0), score(state, 1)], "tricks": state["tricks"].duplicate(),
		"closer": state["closer"]}


static func new_match(first_dealer: int) -> Dictionary:
	return {"scores": [7, 7], "dealer": first_dealer, "hands": 0, "over": false, "winner": -1,
		"dots": 0, "schneider": false}


static func bummerl_apply(m: Dictionary, result: Dictionary) -> Dictionary:
	var out: Dictionary = m.duplicate(true)
	if bool(m["over"]) or not bool(result.get("over", false)):
		return out
	var w := int(result["winner"])
	out["scores"][w] = maxi(0, int(out["scores"][w]) - int(result["game_points"]))
	out["hands"] = int(out["hands"]) + 1
	out["dealer"] = 1 - int(out["dealer"])
	if int(out["scores"][w]) == 0:
		out["over"] = true
		out["winner"] = w
		out["schneider"] = int(out["scores"][1 - w]) == 7
		out["dots"] = 2 if out["schneider"] else 1
	return out


static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if float(v) == floorf(float(v)) else v
		TYPE_ARRAY:
			var a: Array = []
			for x in v:
				a.append(normalize(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = normalize(v[k])
			return d
	return v
