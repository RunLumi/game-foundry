extends RefCounted
## One person against one computer player: the Bummerl, the hand on the table, the last finished
## hand and the tally. This is the only place the screens touch the rules engine. The person is
## always seat 0. The computer player is asked through AI.choose with SeatView.of(hand, 1) and is
## never handed the hand state itself.
const Rules = preload("res://scripts/rules.gd")
const Deal = preload("res://scripts/deal.gd")
const SeatView = preload("res://scripts/seat_view.gd")
const Tally = preload("res://scripts/tally.gd")
const AI = preload("res://scripts/ai.gd")
const Hint = preload("res://scripts/hint.gd")

const ME := 0
const THEM := 1

var game: Dictionary = {}       ## the Bummerl: Rules.new_match
var hand: Dictionary = {}       ## the hand being played, or the finished one until the next is dealt
var last_hand: Dictionary = {}  ## the last finished hand, for "Open the pack"
var tally: Dictionary = Tally.empty()
var level := 1                  ## 0, 1, 2 (the engine counts 1, 2, 3)
var count_points := true        ## "Count my points for me"
## The Bummerl score before the finished hand was written down, for the result page.
var before: Array = [7, 7]


func options() -> Dictionary:
	# The computer's points are always counted for it: it goes out the moment it has 66 (the table
	# shows that as its call), so it never leaves a 66 unsaid. The player's follow the switch.
	return {"auto_claim": [count_points, true], "tournament_close": false}


func has_game() -> bool:
	return not game.is_empty() and not bool(game.get("over", false))


func has_hand() -> bool:
	return not hand.is_empty()


func hand_over() -> bool:
	return has_hand() and Rules.is_over(hand)


## Are the player's points counted by the game in the hand on the table? (The switch on the
## slate changes with the next deal; the hand keeps the rule it was dealt under.)
func counting() -> bool:
	if has_hand():
		return bool(hand["options"]["auto_claim"][ME])
	return count_points


func my_turn() -> bool:
	return has_hand() and not Rules.is_over(hand) and int(hand["turn"]) == ME


func new_game(first_dealer: int = THEM) -> void:
	game = Rules.new_match(first_dealer)
	hand = {}
	before = [7, 7]


## Shuffles and deals the next hand. The seed comes from the operating system and from nothing
## else; the tally counts the deal before a card is shown.
func deal(seed_override: Variant = null) -> void:
	if not has_game():
		var first := THEM
		if not game.is_empty() and int(game.get("winner", -1)) >= 0:
			first = int(game["winner"])   # the winner of the last Bummerl deals the next one
		new_game(first)
	var seed_value: int = Deal.os_seed() if seed_override == null else int(seed_override)
	hand = Rules.new_hand(seed_value, int(game["dealer"]), options())
	tally = Tally.add_hand(tally, hand["pack"], int(hand["dealer"]))


func view() -> Dictionary:
	return SeatView.of(hand, ME)


func legal() -> Array:
	return Rules.legal_actions(hand) if my_turn() else []


func can(kind: String) -> bool:
	for a: Dictionary in legal():
		if a["type"] == kind:
			return true
	return false


func can_play(card: int) -> bool:
	for a: Dictionary in legal():
		if a["type"] == "play" and int(a["card"]) == card:
			return true
	return false


## 20 or 40 if the player may show a marriage by leading `card`, else 0.
func marriage_value(card: int) -> int:
	for a: Dictionary in legal():
		if a["type"] == "marriage" and int(a["card"]) == card:
			return 40 if int(a["suit"]) == int(hand["trump_suit"]) else 20
	return 0


## The suits the player could show a marriage in right now.
func marriage_suits() -> Array:
	var out: Array = []
	for a: Dictionary in legal():
		if a["type"] == "marriage" and not out.has(int(a["suit"])):
			out.append(int(a["suit"]))
	return out


## The player's move, then every move the computer owes. Returns {"ok", "error", "steps"}: one
## step per accepted action, each {"seat", "action", "events", "state"}, for the table to show.
func act(action: Dictionary) -> Dictionary:
	if not my_turn():
		return {"ok": false, "error": "not_your_turn", "steps": []}
	var got: Dictionary = Rules.apply(hand, action)
	if not bool(got["ok"]):
		return {"ok": false, "error": got["error"], "steps": []}
	hand = got["state"]
	var steps: Array = [{"seat": ME, "action": action, "events": got["events"], "state": hand}]
	steps.append_array(answer())
	return {"ok": true, "error": "", "steps": steps}


## The computer's moves until it is the player's turn or the hand is over.
func answer() -> Array:
	var steps: Array = []
	var guard := 0
	while has_hand() and not Rules.is_over(hand) and int(hand["turn"]) == THEM and guard < 40:
		guard += 1
		var action: Dictionary = AI.choose(SeatView.of(hand, THEM), level + 1, randi())
		var got: Dictionary = Rules.apply(hand, action)
		if not bool(got["ok"]):
			# The computer offered something the rules refuse: play its first legal action instead
			# of stopping the game, and say so in the log.
			push_warning("AI offered %s: %s" % [str(action), got["error"]])
			action = Rules.legal_actions(hand)[0]
			got = Rules.apply(hand, action)
		hand = got["state"]
		steps.append({"seat": THEM, "action": action, "events": got["events"], "state": hand})
	if Rules.is_over(hand):
		_write_down()
	return steps


## The finished hand goes on the slate exactly once.
func _write_down() -> void:
	if hand.get("written", false):
		return
	before = (game["scores"] as Array).duplicate()
	game = Rules.bummerl_apply(game, Rules.hand_result(hand))
	hand["written"] = true
	last_hand = hand


func result() -> Dictionary:
	return Rules.hand_result(hand) if has_hand() else {}


func hint() -> Dictionary:
	if not my_turn():
		return {}
	return Hint.for_view(view())


func report() -> Array:
	return Deal.report(last_hand) if not last_hand.is_empty() else []


## The fingerprint of a hand's sealed pack (Deal.fingerprint), or "" without a hand. The table
## shows it before the first card; "Open the pack" shows it again beside the shuffle number.
static func print_of(state: Dictionary) -> String:
	if state.is_empty():
		return ""
	return Deal.fingerprint(int(str(state["seed"])), state["pack"])


func fingerprint() -> String:
	return print_of(hand)


## May "Open the pack" say of the last finished hand that its pack was shuffled once and never
## touched? Only if that hand follows from its shuffle number (follows_from_pack).
func last_hand_checked() -> bool:
	return not last_hand.is_empty() and Rules.is_over(last_hand) and follows_from_pack(last_hand)


# --- saving --------------------------------------------------------------------------------

func snapshot(into: Dictionary) -> void:
	into["match"] = game.duplicate(true)
	into["match"]["before"] = before.duplicate()
	into["hand"] = hand.duplicate(true)
	into["last_hand"] = last_hand.duplicate(true)
	into["tally"] = tally.duplicate(true)
	# The fingerprint that is on the table, saved with the pack it belongs to.
	into["print"] = fingerprint()


## Takes over what Ledger.read returned. Ledger has already asked `accepts` about the Bummerl and
## the two hands and emptied what failed; here the pieces are checked against each other.
func restore(from: Dictionary) -> void:
	var m: Variant = from.get("match", {})
	game = (m as Dictionary).duplicate(true) if typeof(m) == TYPE_DICTIONARY else {}
	before = [7, 7]
	if game.has("before"):
		if _pair(game["before"], 0, 7):
			before = (game["before"] as Array).duplicate()
		game.erase("before")
	var h: Variant = from.get("hand", {})
	hand = (h as Dictionary).duplicate(true) if typeof(h) == TYPE_DICTIONARY else {}
	var l: Variant = from.get("last_hand", {})
	last_hand = (l as Dictionary).duplicate(true) if typeof(l) == TYPE_DICTIONARY else {}
	var t: Variant = from.get("tally", {})
	tally = (t as Dictionary).duplicate(true) if typeof(t) == TYPE_DICTIONARY and accepts("tally", t) else Tally.empty()
	if game.is_empty():
		hand = {}
	if not hand.is_empty():
		# The fingerprint saved with the hand must be the one its pack gives; a finished hand must
		# have been written on the slate (it is written in the same step that ends it); and a
		# finished Bummerl has no hand still running.
		var saved_print: Variant = from.get("print", "")
		var over := Rules.is_over(hand)
		if typeof(saved_print) != TYPE_STRING or saved_print != print_of(hand) \
				or (over and hand.get("written", false) != true) or (not over and bool(game.get("over", false))):
			hand = {}
	if not last_hand.is_empty() and not Rules.is_over(last_hand):
		last_hand = {}


## Is this saved dictionary something the rules can go on with? Used by the save file's reader,
## so a damaged or hand-edited file can never reach Rules.apply or the screens.
static func accepts(kind: String, d: Dictionary) -> bool:
	match kind:
		"tally":
			for key in ["hands", "trump_aces", "marriages", "royal_marriages", "points"]:
				if not _pair(d.get(key), 0, 1000000000):
					return false
			return true
		"match":
			return _match_ok(d)
		"hand":
			return follows_from_pack(d)
	return false


static func _pair(v: Variant, low: int, high: int) -> bool:
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != 2:
		return false
	for x: Variant in v:
		if typeof(x) != TYPE_INT or x < low or x > high:
			return false
	return true


static func _int_in(v: Variant, low: int, high: int) -> bool:
	return typeof(v) == TYPE_INT and v >= low and v <= high


static func _match_ok(d: Dictionary) -> bool:
	if not _pair(d.get("scores"), 0, 7) or typeof(d.get("over")) != TYPE_BOOL or typeof(d.get("schneider")) != TYPE_BOOL:
		return false
	if not _int_in(d.get("dealer"), 0, 1) or not _int_in(d.get("hands"), 0, 1000000) or not _int_in(d.get("winner"), -1, 1) \
			or not _int_in(d.get("dots"), 0, 2):
		return false
	if d.has("before") and not _pair(d["before"], 0, 7):
		return false
	var scores: Array = d["scores"]
	var taken: int = 14 - int(scores[0]) - int(scores[1])
	# Every hand takes 1 to 3 off one of the two numbers.
	if taken < int(d["hands"]) or taken > 3 * int(d["hands"]):
		return false
	if d["over"]:
		var w: int = d["winner"]
		return w >= 0 and int(scores[w]) == 0 and int(scores[1 - w]) > 0 and d["schneider"] == (int(scores[1 - w]) == 7) \
			and int(d["dots"]) == (2 if d["schneider"] else 1)
	return int(d["winner"]) == -1 and int(scores[0]) > 0 and int(scores[1]) > 0 and int(d["dots"]) == 0 and not d["schneider"]


# --- the saved hand must follow from its pack ----------------------------------------------

## True when the saved hand is one that play can have reached from the pack its seed shuffles:
## the hand is dealt again from the seed and the saved tricks, marriages, swap and close are
## played through the rules; the result must be the saved state, key for key. So the talon is
## the tail of the pack in order, the trump card is place 7 or the jack swapped for it, every
## draw came off the top, and every number (tricks, points, who drew what, the result) is the
## one the rules give. Anything else in a file (a card moved, a number changed, a wrong type)
## fails, and the caller deals a new hand.
static func follows_from_pack(d: Dictionary) -> bool:
	var seed_text: Variant = d.get("seed")
	if typeof(seed_text) != TYPE_STRING or not (seed_text as String).is_valid_int() or str(int(seed_text)) != seed_text:
		return false
	if not _int_in(d.get("dealer"), 0, 1):
		return false
	var opts: Variant = d.get("options")
	if typeof(opts) != TYPE_DICTIONARY or (opts as Dictionary).size() != 2 or typeof(opts.get("tournament_close")) != TYPE_BOOL:
		return false
	var auto: Variant = opts.get("auto_claim")
	if typeof(auto) != TYPE_ARRAY or (auto as Array).size() != 2 or typeof(auto[0]) != TYPE_BOOL or typeof(auto[1]) != TYPE_BOOL:
		return false
	# What the replay reads from the file before it can compare anything.
	if typeof(d.get("phase")) != TYPE_STRING or typeof(d.get("closed")) != TYPE_BOOL:
		return false
	if not _int_in(d.get("exchanged_by"), -1, 1) or not _int_in(d.get("closer"), -1, 1) or not _int_in(d.get("lead_card"), -1, 19):
		return false
	if typeof(d.get("log")) != TYPE_ARRAY or typeof(d.get("marriages")) != TYPE_ARRAY or (d["log"] as Array).size() > 10:
		return false
	for t: Variant in d["log"]:
		if typeof(t) != TYPE_DICTIONARY or not _int_in(t.get("lead"), 0, 19) or not _int_in(t.get("reply"), 0, 19):
			return false
	for m: Variant in d["marriages"]:
		if typeof(m) != TYPE_DICTIONARY or not _int_in(m.get("seat"), 0, 1) or not _int_in(m.get("suit"), 0, 3) or not _int_in(m.get("trick_no"), 0, 9):
			return false
	var want: Dictionary = d.duplicate(true)
	# The two marks the screens add to a finished hand (scored once, counted once).
	for key in ["written", "counted"]:
		if want.has(key):
			if typeof(want[key]) != TYPE_BOOL or d["phase"] != "over":
				return false
			want.erase(key)
	var start: Dictionary = Rules.new_hand(int(seed_text), int(d["dealer"]), opts)
	if want.size() != start.size() or want.get("pack") != start["pack"]:
		return false
	return _reaches(start, want)


static func _reaches(st: Dictionary, want: Dictionary) -> bool:
	if st == want:
		return true
	if st["phase"] == "over":
		return false
	var log: Array = want["log"]
	var k: int = st["trick_no"]
	if k > log.size() or (st["log"] as Array) != log.slice(0, k):
		return false
	if st["phase"] == "follow":
		return k < log.size() and _then(st, {"type": "play", "card": log[k]["reply"]}, want)
	var seat: int = st["turn"]
	if int(want["exchanged_by"]) == seat and int(st["exchanged_by"]) < 0 and _then(st, {"type": "exchange"}, want):
		return true
	if want["closed"] and int(want["closer"]) == seat and not st["closed"] and _then(st, {"type": "close"}, want):
		return true
	var last := k == log.size()
	var ends: bool = last and want["phase"] == "over"
	if ends and int(want["lead_card"]) < 0 and _then(st, {"type": "claim"}, want):
		return true
	var card: int = int(want["lead_card"]) if last else int(log[k]["lead"])
	if card < 0:
		return false
	for m: Dictionary in want["marriages"]:
		if int(m["seat"]) == seat and int(m["trick_no"]) == k and int(m["suit"]) == card / 5:
			if ends and _then(st, {"type": "marriage", "suit": card / 5, "card": card, "claim": true}, want):
				return true
			return _then(st, {"type": "marriage", "suit": card / 5, "card": card}, want)
	return _then(st, {"type": "play", "card": card}, want)


static func _then(st: Dictionary, action: Dictionary, want: Dictionary) -> bool:
	var got: Dictionary = Rules.apply(st, action)
	return bool(got["ok"]) and _reaches(got["state"], want)
