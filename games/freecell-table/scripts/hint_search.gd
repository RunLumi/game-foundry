extends RefCounted
## The kept winning line that hints follow, and the one-move guess for a deal that is not known
## to be winnable. `h` is the main scene; its hint_* vars hold the state.

const R = preload("res://scripts/rules.gd")


## A position with its places: the line names columns and cells by number, so the same cards in
## other places need a new line.
static func place(st: Dictionary) -> String:
	return str([st["cols"], st["cells"], st["found"]])


## The next move of the last solver line, when the player has just played its first move.
static func cached_move(h) -> Dictionary:
	if h.hint_line.is_empty() or place(h.st) != h.hint_line_key:
		return {}
	h.hint_line = h.hint_line.slice(1)
	if h.hint_line.is_empty() or not R.can_move(h.st, h.hint_line[0]):
		h._clear_hint_line()
		return {}
	h.hint_line_key = place(h._settled(R.apply(h.st, h.hint_line[0])))
	return h.hint_line[0]


## The best one-move guess by score. Moves that just undo the last move are passed over unless
## nothing else is legal; {} only when no move exists at all.
static func greedy(h) -> Dictionary:
	var pick := _best_guess(h, true)
	if pick.is_empty():
		pick = _best_guess(h, false)
	return pick


static func _best_guess(h, skip_last: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1000000
	var last_key := R.key(h.undo_stack[h.undo_stack.size() - 1]["state"]) if not h.undo_stack.is_empty() else ""
	for m in R.legal_moves(h.st):
		var nx := R.apply(h.st, m)
		var k := R.key(nx)
		if skip_last and k == last_key:
			continue
		var sc := R._score(nx)
		if m["to"] == "found":
			sc += 40
		if m["to"] == "cell":
			sc -= 8
		if sc > best_score:
			best_score = sc
			best = m
	return best
