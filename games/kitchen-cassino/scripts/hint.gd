## A move to suggest, with one reason that is a fact about the position. The move is the steady
## computer player's, worked from what the seat has seen; the reason is read off the move afterwards
## and never says that the move is the right one.
##
## The reasons, and what each one means on screen:
##   only_move        there is nothing else to do
##   sweep            this takes everything on the table, and sweeps count in this game
##   big_casino       this puts the 10 of diamonds in your pile
##   little_casino    this puts the 2 of spades in your pile
##   aces             this puts an ace in your pile
##   spades           this puts a spade in your pile
##   most_cards       no other take puts more cards in your pile
##   take             this takes cards (none of the above is true of it)
##   build_for_later  this makes or adds to a build you hold the card for
##   safe_trail       the card scores nothing itself (not an ace, a spade or the 10 of diamonds), and no
##                    unseen card could then take the whole table, or take in one move a scoring card it
##                    could not take before (what the other side might build with it is not looked at)
##   lay_down         this lays a card on the table (no more is claimed)
## See the "## API" block in rules.gd.
class_name Hint
extends RefCounted

const _Rules := preload("rules.gd")
const _AI := preload("ai.gd")

const REASONS := ["only_move", "sweep", "big_casino", "little_casino", "aces", "spades",
	"most_cards", "take", "build_for_later", "safe_trail", "lay_down"]


## {"action", "reason", "cards"}; with no move to make, an empty action and an empty reason.
static func for_view(view: Dictionary) -> Dictionary:
	var action: Dictionary = _AI.choose(view, 1, 0)
	if action.is_empty():
		return {"action": {}, "reason": "", "cards": []}
	var hands: Array = [[], []]
	hands[view["seat"]] = view["hand"]
	var position := {"turn": view["seat"], "hands": hands, "table": view["table"], "builds": view["builds"], "over": false}
	var legal: Array = _Rules.legal_actions(position)
	if legal.size() == 1:
		return _answer(action, "only_move", [action["card"]])
	if action["type"] == "capture":
		return _about_a_take(view, action, legal)
	if action["type"] == "build":
		return _answer(action, "build_for_later", _build_cards(view, action))
	var reason := "safe_trail" if _is_safe(view, action["card"]) else "lay_down"
	return _answer(action, reason, [action["card"]])


static func _answer(action: Dictionary, reason: String, cards: Array) -> Dictionary:
	return {"action": action, "reason": reason, "cards": cards}


static func _pile(view: Dictionary, action: Dictionary) -> Array:
	var out: Array = [action["card"]]
	out.append_array(action["loose"])
	for build in view["builds"]:
		if action["builds"].has(build["id"]):
			out.append_array(build["cards"])
	return out


static func _about_a_take(view: Dictionary, action: Dictionary, legal: Array) -> Dictionary:
	var pile := _pile(view, action)
	var empties: bool = action["loose"].size() == view["table"].size() and action["builds"].size() == view["builds"].size()
	if empties and view["options"].get("sweeps", true):
		return _answer(action, "sweep", pile)
	if pile.has(_Rules.BIG_CASINO):
		return _answer(action, "big_casino", [_Rules.BIG_CASINO])
	if pile.has(_Rules.LITTLE_CASINO):
		return _answer(action, "little_casino", [_Rules.LITTLE_CASINO])
	var aces: Array = pile.filter(func(c: int) -> bool: return _Rules.rank(c) == 0)
	if not aces.is_empty():
		return _answer(action, "aces", aces)
	var spades: Array = pile.filter(func(c: int) -> bool: return _Rules.suit(c) == 3)
	if not spades.is_empty():
		return _answer(action, "spades", spades)
	for other in legal:
		if other["type"] == "capture" and _pile(view, other).size() > pile.size():
			return _answer(action, "take", pile)
	return _answer(action, "most_cards", pile)


## The cards of the build as it will stand after the move.
static func _build_cards(view: Dictionary, action: Dictionary) -> Array:
	var out: Array = [action["card"]]
	out.append_array(action["loose"])
	for build in view["builds"]:
		if build["id"] == action["onto"]:
			out.append_array(build["cards"])
	return out


static func _scores(card: int) -> bool:
	return _Rules.rank(card) == 0 or card == _Rules.BIG_CASINO or _Rules.suit(card) == 3


## Could a card of this kind take `target` from these loose cards, alone or as part of a sum?
static func _reaches(unseen: int, target: int, table: Array) -> bool:
	if _Rules.is_face(unseen):
		return _Rules.rank(target) == _Rules.rank(unseen)
	var need := _Rules.value(unseen) - _Rules.value(target)
	if _Rules.is_face(target) or need < 0:
		return false
	var sums := 1  # bit s set: some of the other cards add to s
	for c: int in table:
		if c != target and not _Rules.is_face(c):
			sums |= sums << _Rules.value(c)
	return sums & (1 << need) != 0


static func _is_safe(view: Dictionary, card: int) -> bool:
	if _scores(card):
		return false
	var table: Array = view["table"]
	var after: Array = table.duplicate()
	after.append(card)
	after.sort()
	var ids: Array = []
	var builds: Array = []
	for build in view["builds"]:
		ids.append(build["id"])
		builds.append({"id": build["id"], "value": build["value"], "owner": -1})
	ids.sort()
	var tried := {}
	for unseen: int in view["unseen"]:
		var kind := _Rules.rank(unseen)
		if tried.has(kind):
			continue
		tried[kind] = true
		# The rules are asked whether this card could take the whole table.
		var theirs := {"turn": 0, "hands": [[unseen], []], "table": after, "builds": builds, "over": false}
		if _Rules.check(theirs, {"type": "capture", "card": unseen, "loose": after, "builds": ids}) == "":
			return false
		for target: int in table:
			if _scores(target) and not _reaches(unseen, target, table) and _reaches(unseen, target, after):
				return false
	return true
