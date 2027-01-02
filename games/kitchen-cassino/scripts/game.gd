extends RefCounted
## What is going on at the table, with no screen: the game to 21, the hand in play, the
## player's choices and the counts. Every move is saved at once as {seed, dealer, options,
## log}; a saved hand comes back only if the rules accept its whole log again.

const Rules = preload("res://scripts/rules.gd")
const Deal = preload("res://scripts/deal.gd")
const SeatView = preload("res://scripts/seat_view.gd")
const AI = preload("res://scripts/ai.gd")
const Hint = preload("res://scripts/hint.gd")
const Tally = preload("res://scripts/tally.gd")
const Keeper = preload("res://scripts/keeper.gd")

## Seats: the player is 0, the relative across the table is 1.
const YOU := 0
const THEM := 1
## Coach steps 0..2, then done.
const COACHED := 3

var settings := default_settings()
## {"points", "hands", "winner", "options", ...} from the rules, or {} before the first game.
var match_state := {}
## Which relative the current game is against, 0..2.
var opponent := 0
var hand := {}
var scored := false
## The finished hand's receipt has been on screen.
var seen := false
var next_dealer := THEM
var tally: Dictionary = Tally.new_record()
## Hands finished since install.
var completed := 0
var started := 0
## False for the screen captures, which must not touch the player's save.
var store := true


static func default_settings() -> Dictionary:
	return {"level": 0, "speed": 1, "sweeps": true, "to_11": false, "four": false, "large": false,
		"calm": false, "lang": "", "coach": 0}


func game_open() -> bool:
	return not match_state.is_empty() and int(match_state.get("winner", -1)) < 0


func in_hand() -> bool:
	return not hand.is_empty() and not bool(hand["over"])


func hand_over() -> bool:
	return not hand.is_empty() and bool(hand["over"])


func level() -> int:
	return opponent if not match_state.is_empty() else int(settings["level"])


func target() -> int:
	return Rules.target(match_state.get("options", {"to_11": settings["to_11"]}))


func points() -> Array:
	return match_state.get("points", [0, 0])


func hand_number() -> int:
	return int(match_state.get("hands", 0)) + (0 if scored else 1)


func hand_options() -> Dictionary:
	var to_11: bool = match_state.get("options", {}).get("to_11", settings["to_11"])
	return {"sweeps": bool(settings["sweeps"]), "to_11": to_11}


func new_game(hand_seed: int = -1) -> void:
	opponent = int(settings["level"])
	match_state = Rules.match_new({"sweeps": bool(settings["sweeps"]), "to_11": bool(settings["to_11"])})
	next_dealer = THEM
	deal_hand(hand_seed)


func deal_hand(hand_seed: int = -1) -> void:
	var number := hand_seed if hand_seed >= 0 else Deal.new_seed()
	hand = Rules.new_hand(number, next_dealer, hand_options())
	scored = false
	seen = false
	started = int(Time.get_unix_time_from_system())
	save()


## The sealed pack's mark for the hand in play.
func fingerprint() -> String:
	if hand.is_empty():
		return ""
	return Deal.fingerprint(int(hand["seed"]), Deal.shuffle(int(hand["seed"])))


## A move as the slip shows it, from the state before it is made.
static func describe(state: Dictionary, action: Dictionary) -> Dictionary:
	var why: Dictionary = Rules.explain(state, action)
	var kind := String(why.get("kind", action["type"]))
	var card := int(action["card"])
	var builds := {}
	for b in state.get("builds", []):
		builds[int(b["id"])] = b
	var parts: Array = []
	var groups: Array = why.get("groups", [])
	var value := int(why.get("value", 0))
	if action["type"] == "build":
		value = int(action["value"])
	for i in groups.size():
		var g: Array = groups[i]
		if kind == "raise" and i == 0:
			var onto := int(action.get("onto", -1))
			if builds.has(onto):
				parts.append({"peg": int(builds[onto]["value"])})
				parts.append({"cards": [card], "plus": true})
				continue
		parts.append({"cards": g.duplicate()})
	if action["type"] == "capture":
		for id in action.get("builds", []):
			if builds.has(int(id)):
				parts.append({"peg": int(builds[int(id)]["value"])})
	return {"seat": int(state["turn"]), "kind": kind, "card": card, "value": value, "parts": parts, "sweep": false}


## Plays one action for whoever's turn it is. {"error": code} leaves everything as it was;
## otherwise {"events", "move"}.
func play(action: Dictionary) -> Dictionary:
	if hand.is_empty():
		return {"error": "game_over"}
	var code: String = Rules.check(hand, action)
	if code != "":
		return {"error": code}
	var move := describe(hand, action)
	var result: Dictionary = Rules.apply(hand, action)
	if result.has("error"):
		return {"error": result["error"]}
	hand = result["state"]
	for e in result["events"]:
		if e["kind"] == "sweep" and bool(hand["options"].get("sweeps", true)):
			move["sweep"] = true
	save()
	return {"events": result["events"], "move": move}


## The last move made in this hand, rebuilt from the log (after a restart).
func last_move() -> Dictionary:
	if hand.is_empty() or (hand["log"] as Array).is_empty():
		return {}
	var log: Array = hand["log"]
	var before: Dictionary = Rules.replay(int(hand["seed"]), int(hand["dealer"]), hand["options"], log.slice(0, log.size() - 1))
	if before.get("error", "") != "":
		return {}
	return describe(before["state"], log[log.size() - 1])


## Who got the cards left on the table when the hand ended: {"seat", "cards"}, or {}.
func residue() -> Dictionary:
	if not hand_over() or (hand["log"] as Array).is_empty():
		return {}
	var log: Array = hand["log"]
	var before: Dictionary = Rules.replay(int(hand["seed"]), int(hand["dealer"]), hand["options"], log.slice(0, log.size() - 1))
	if before.get("error", "") != "":
		return {}
	var last: Dictionary = Rules.apply(before["state"], log[log.size() - 1])
	for event in last.get("events", []):
		if event["kind"] == "residue":
			return {"seat": event["seat"], "cards": event["cards"]}
	return {}


## Counts a finished hand once: the score goes on the game, the tally grows.
func finish() -> bool:
	if not hand_over() or scored:
		return false
	match_state = Rules.match_apply(match_state, Rules.score(hand))
	tally = Tally.add_hand(tally, hand)
	completed += 1
	scored = true
	next_dealer = 1 - int(hand["dealer"])
	save()
	return true


func score() -> Dictionary:
	return Rules.score(hand)


func computer_action() -> Dictionary:
	var view: Dictionary = SeatView.of(hand, int(hand["turn"]))
	return AI.choose(view, level(), number_from(view))


## The computer's random number, worked out from its own view alone: the pack's number and the
## cards it has not seen play no part.
static func number_from(view: Dictionary) -> int:
	return var_to_str(view).sha256_text().substr(0, 15).hex_to_int()


func hint() -> Dictionary:
	return Hint.for_view(SeatView.of(hand, YOU))


# ---- saving -----------------------------------------------------------------------------------

func save() -> void:
	if not store:
		return
	var data := {"v": 1, "settings": settings, "opponent": opponent, "scored": scored, "seen": seen, "next_dealer": next_dealer,
		"tally": tally, "completed": completed, "started": started, "match": {}, "hand": {}}
	if not match_state.is_empty():
		data["match"] = {"points": match_state["points"], "hands": match_state["hands"], "winner": match_state["winner"],
			"sweeps": match_state["options"].get("sweeps", true), "to_11": match_state["options"].get("to_11", false)}
	if not hand.is_empty():
		# The seed as text: a JSON number cannot hold 63 bits.
		data["hand"] = {"seed": str(hand["seed"]), "dealer": hand["dealer"], "options": hand["options"], "log": hand["log"]}
	Keeper.write(data)


func load_saved() -> void:
	var data := Keeper.read()
	if data.is_empty() or Keeper.whole(data.get("v"), 1, 1, 0) != 1:
		return
	_take_settings(data.get("settings"))
	completed = Keeper.whole(data.get("completed"), 0, 1000000, 0)
	next_dealer = Keeper.whole(data.get("next_dealer"), 0, 1, THEM)
	opponent = Keeper.whole(data.get("opponent"), 0, 2, 0)
	started = Keeper.whole(data.get("started"), 0, 100000000000, 0)
	_take_tally(data.get("tally"))
	if not _take_match(data.get("match")):
		return
	var kept: Variant = data.get("hand")
	if typeof(kept) != TYPE_DICTIONARY:
		return
	var state := _restore_hand(kept)
	if state.is_empty():
		return
	hand = state
	scored = typeof(data.get("scored")) == TYPE_BOOL and data["scored"] and bool(hand["over"])
	seen = scored and typeof(data.get("seen")) == TYPE_BOOL and data["seen"]
	# A hand that ended as the app was killed is still owed its score.
	if hand_over() and not scored:
		finish()


func _take_settings(v: Variant) -> void:
	if typeof(v) != TYPE_DICTIONARY:
		return
	for key in ["sweeps", "to_11", "four", "large", "calm"]:
		if typeof(v.get(key)) == TYPE_BOOL:
			settings[key] = v[key]
	settings["level"] = Keeper.whole(v.get("level"), 0, 2, 0)
	settings["speed"] = Keeper.whole(v.get("speed"), 0, 2, 1)
	settings["coach"] = Keeper.whole(v.get("coach"), 0, COACHED, 0)
	if typeof(v.get("lang")) == TYPE_STRING and (v["lang"] as String).length() <= 10:
		settings["lang"] = v["lang"]


func _take_tally(v: Variant) -> void:
	if typeof(v) != TYPE_DICTIONARY:
		return
	var fresh: Dictionary = Tally.new_record()
	for key in fresh:
		if typeof(fresh[key]) == TYPE_ARRAY:
			var pair: Variant = Keeper.whole_list(v.get(key), 0, 10000000, 2)
			if pair == null or (pair as Array).size() != 2:
				return
			fresh[key] = pair
		else:
			fresh[key] = Keeper.whole(v.get(key), 0, 10000000, 0)
	tally = fresh


func _take_match(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY or (v as Dictionary).is_empty():
		return false
	var pts: Variant = Keeper.whole_list(v.get("points"), 0, 1000, 2)
	if pts == null or (pts as Array).size() != 2 or typeof(v.get("to_11")) != TYPE_BOOL or typeof(v.get("sweeps")) != TYPE_BOOL:
		return false
	var game: Dictionary = Rules.match_new({"sweeps": v["sweeps"], "to_11": v["to_11"]})
	game["points"] = pts
	game["hands"] = Keeper.whole(v.get("hands"), 0, 10000, 0)
	game["winner"] = Keeper.whole(v.get("winner"), -1, 1, -1)
	match_state = game
	return true


## The saved hand played again from its number. Anything odd and it is not there at all.
func _restore_hand(kept: Dictionary) -> Dictionary:
	var text: Variant = kept.get("seed")
	if typeof(text) != TYPE_STRING or (text as String).length() > 19 or not (text as String).is_valid_int():
		return {}
	var number := (text as String).to_int()
	var dealer := Keeper.whole(kept.get("dealer"), 0, 1, -1)
	var options: Variant = kept.get("options")
	var raw: Variant = kept.get("log")
	if number < 0 or dealer < 0 or typeof(options) != TYPE_DICTIONARY or typeof(raw) != TYPE_ARRAY or (raw as Array).size() > 52:
		return {}
	if typeof(options.get("sweeps")) != TYPE_BOOL or typeof(options.get("to_11")) != TYPE_BOOL:
		return {}
	var log: Array = []
	for item in raw:
		var action := clean_action(item)
		if action.is_empty():
			return {}
		log.append(action)
	var out: Dictionary = Rules.replay(number, dealer, {"sweeps": options["sweeps"], "to_11": options["to_11"]}, log)
	if out.get("error", "") != "" or (out.get("state", {}) as Dictionary).is_empty():
		return {}
	return out["state"]


## An action with the right shape and types, or {}.
static func clean_action(v: Variant) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or typeof(v.get("type")) != TYPE_STRING:
		return {}
	var card := Keeper.whole(v.get("card"), 0, 51, -1)
	if card < 0:
		return {}
	match String(v["type"]):
		"trail":
			return {"type": "trail", "card": card}
		"capture":
			var loose: Variant = Keeper.whole_list(v.get("loose"), 0, 51, 52)
			var builds: Variant = Keeper.whole_list(v.get("builds"), 0, 1000, 52)
			if loose == null or builds == null:
				return {}
			return {"type": "capture", "card": card, "loose": loose, "builds": builds}
		"build":
			var loose: Variant = Keeper.whole_list(v.get("loose"), 0, 51, 52)
			var onto := Keeper.whole(v.get("onto"), -1, 1000, -2)
			var value := Keeper.whole(v.get("value"), 1, 10, -1)
			if loose == null or onto < -1 or value < 0:
				return {}
			return {"type": "build", "card": card, "loose": loose, "onto": onto, "value": value}
	return {}
