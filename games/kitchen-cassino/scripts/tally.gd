## Plain counts of what came to each side since install, for the "The tally" page. Only counts: what
## they mean is for the reader. See the "## API" block in rules.gd.
class_name Tally
extends RefCounted

const _Rules := preload("rules.gd")
const _Deal := preload("deal.gd")
const _PER_SIDE := ["big", "little", "aces", "sweeps"]


static func new_record() -> Dictionary:
	return {"hands": 0, "big": [0, 0], "little": [0, 0], "aces": [0, 0], "sweeps": [0, 0]}


## A new record with one finished hand added. A hand still being played changes nothing, so that a
## hand is counted once. "Dealt" means put into a hand: a card laid on the table went to no side.
static func add_hand(record: Dictionary, state: Dictionary) -> Dictionary:
	if not bool(state.get("over", false)):
		return record
	var out := new_record()
	# A record read back from a file may lack a key or hold floats.
	out["hands"] = int(record.get("hands", 0)) + 1
	for key in _PER_SIDE:
		var old: Array = record.get(key, [0, 0])
		out[key] = [int(old[0]), int(old[1])]
	var plan: Array = _Deal.plan(state["dealer"])
	var pack: Array = state["pack"]
	for i in int(state["next_card"]):
		var to: int = plan[i]["to"]
		if to < 0:
			continue
		var card: int = pack[i]
		if card == _Rules.BIG_CASINO:
			out["big"][to] += 1
		elif card == _Rules.LITTLE_CASINO:
			out["little"][to] += 1
		elif _Rules.rank(card) == 0:
			out["aces"][to] += 1
	for seat in 2:
		out["sweeps"][seat] += int(state["sweeps"][seat])
	return out
