## What one seat has seen, and nothing more. The computer player and the hint get only this.
## See the "## API" block in rules.gd.
class_name SeatView
extends RefCounted


static func of(state: Dictionary, seat: int) -> Dictionary:
	var other := 1 - seat
	var pack: Array = state["pack"]
	var unseen: Array = pack.slice(int(state["next_card"]))
	unseen.append_array(state["hands"][other])
	# Sorted, so that the list says which cards are out of sight and nothing about where they are.
	unseen.sort()
	return {
		"seat": seat,
		"hand": (state["hands"][seat] as Array).duplicate(),
		"table": (state["table"] as Array).duplicate(),
		"builds": (state["builds"] as Array).duplicate(true),
		"taken": (state["taken"] as Array).duplicate(true),
		"sweeps": (state["sweeps"] as Array).duplicate(),
		"other_count": (state["hands"][other] as Array).size(),
		"pack_left": pack.size() - int(state["next_card"]),
		"dealer": state["dealer"],
		"turn": state["turn"],
		"deal_no": state["deal_no"],
		"options": (state["options"] as Dictionary).duplicate(true),
		"unseen": unseen,
		"last_capturer": state["last_capturer"],
		"over": state["over"],
	}
