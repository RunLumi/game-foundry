extends RefCounted
## The look back after a lost game: the last turn at which the player was still level, and a
## better move there. Pure; the scene runs it on a thread. It walks back from the end, so it
## stops early. "Level" is what the search sees, not a proof.

const R = preload("res://scripts/rules.gd")
const Swift = preload("res://scripts/swift.gd")
const LEVEL := -60  # more than half a man down is no longer level
const LOST := 60  # the played move cost at least this much against the best one
const DEPTH := 5
const BUDGET := 3000
const SURE_BUDGET := 9000
const TURNS := 40


## {"at": index in `history` of the position to go back to, "move": the better move there,
## "turn": which of the player's turns it is}, or {} when no such turn is found.
static func find(history: Array, side: int, jumps_required: bool) -> Dictionary:
	var looked := 0
	for at in range(history.size() - 2, -1, -1):
		if int(history[at]["side"]) != side:
			continue
		looked += 1
		if looked > TURNS:
			break
		var board: Array = history[at]["board"]
		var moves := R.legal_moves(board, side, jumps_required)
		if moves.size() < 2:
			continue
		if _best(board, side, moves, jumps_required, DEPTH, BUDGET)[0] < LEVEL:
			continue
		# Looks level: look again with more care, and at what the move played was worth.
		var sure := _best(board, side, moves, jumps_required, DEPTH + 4, SURE_BUDGET)
		if sure[0] < LEVEL:
			continue
		var next: Array = history[at + 1]["board"]
		var played := -1
		for i in moves.size():
			if R.apply(board, moves[i]) == next:
				played = i
		if played == sure[1] or (played >= 0 and sure[0] - sure[2][played] < LOST):
			continue
		return {"at": at, "move": moves[sure[1]], "turn": _turn(history, at, side)}
	return {}


## Which of the player's turns this is. The saved counts know it even when the start of a very
## long game is no longer kept; bare histories are counted.
static func _turn(history: Array, at: int, side: int) -> int:
	if history[at].has("stats") and side == R.DARK:
		return int(history[at]["stats"][0]) + 1
	var n := 0
	for i in at + 1:
		n += 1 if int(history[i]["side"]) == side else 0
	return n


## [best score, its index, all scores] for `side`.
static func _best(board: Array, side: int, moves: Array, jumps_required: bool, depth: int, budget: int) -> Array:
	var search := Swift.new()
	search.begin(jumps_required, budget)
	var scores := search.rate(board, side, moves, depth, LOST)
	var best: int = scores.max()
	return [best, scores.find(best), scores]
