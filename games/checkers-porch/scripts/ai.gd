extends RefCounted
## The computer neighbours (DESIGN §Opponents), pure and static: choose() reads a board and
## returns one legal move. The search is swift.gd. A budget is a number of positions, never a
## time, so a neighbour plays the same on every phone. The gentle ones slip the way people do:
## `noise` blurs what they think of each move, `slip` is how often they just move something,
## `blind` how often they do not look at the answer to their move (Pearl never does).
## Nobody walks back into an earlier position while ahead: `history` is the game so far.
## Level numbers are stored in saves: 0 June, 1 Walt, 2 Rosa (from 1.0), 3 Pearl, 4 Otis, 5 Hank.

const R = preload("res://scripts/rules.gd")
const Swift = preload("res://scripts/swift.gd")

const NODE_BUDGET := 16000
const DEEP_BUDGET := 70000
const TIME_BUDGET_MS := 250
const WIN := Swift.WIN
## From weakest to strongest: the order players see.
const LEVEL_ORDER := [3, 0, 5, 1, 2, 4]
const CONFIG := {
	3: {"depth": 1, "noise": 60, "slip": 0.25, "blind": 1.0, "margin": 0, "budget": 2000},
	0: {"depth": 1, "noise": 60, "slip": 0.10, "blind": 0.45, "margin": 0, "budget": 2000},
	5: {"depth": 3, "noise": 22, "slip": 0.0, "blind": 0.14, "margin": 0, "budget": 6000},
	1: {"depth": 5, "noise": 5, "slip": 0.0, "blind": 0.0, "margin": 0, "budget": 10000},
	2: {"depth": 9, "noise": 0, "slip": 0.0, "blind": 0.0, "margin": 3, "budget": NODE_BUDGET},
	4: {"depth": 40, "noise": 0, "slip": 0.0, "blind": 0.0, "margin": 2, "budget": DEEP_BUDGET},
}


static func config(level: int) -> Dictionary:
	return CONFIG.get(level, CONFIG[1])


## The level above or below, or -1 at the end of the row.
static func step(level: int, by: int) -> int:
	var at := LEVEL_ORDER.find(level) + by
	return LEVEL_ORDER[at] if at >= 0 and at < LEVEL_ORDER.size() else -1


## {"move": Dictionary (empty when none), "score", "depth", "nodes", "ms"} for `side`.
## `rng` gives the slips and the choice between equals; without it the best move is played.
static func choose(board: Array, side: int, jumps_required: bool, level: int, rng: RandomNumberGenerator = null, history: Array = []) -> Dictionary:
	var started := Time.get_ticks_usec()
	var moves: Array = R.legal_moves(board, side, jumps_required)
	var result := {"move": {}, "score": 0, "depth": 0, "nodes": 0, "ms": 0}
	if moves.is_empty():
		result["score"] = -WIN
		return result
	result["move"] = moves[0]
	if moves.size() == 1:
		return result
	var cfg := config(level)
	if rng != null and cfg["slip"] > 0.0 and rng.randf() < cfg["slip"]:
		result["move"] = moves[rng.randi() % moves.size()]
		return result
	var noise: int = cfg["noise"] if rng != null else 0
	var margin: int = cfg["margin"] if rng != null else 0
	var search := Swift.new()
	search.begin(jumps_required, cfg["budget"], history)
	var scores := search.glance(board, side, moves) if rng != null and rng.randf() < cfg["blind"] else \
		search.rate(board, side, moves, cfg["depth"], Swift.INF if noise > 0 else margin)
	result["nodes"] = search.nodes
	result["depth"] = search.depth_done
	result["ms"] = int((Time.get_ticks_usec() - started) / 1000)
	if noise > 0:
		scores = scores.map(func(s: int) -> int: return s + rng.randi_range(-noise, noise) + rng.randi_range(-noise, noise))
	var best: int = scores.max()
	var pool: Array = []
	for i in moves.size():
		if scores[i] >= best - margin:
			pool.append(i)
	var pick: int = pool[rng.randi() % pool.size()] if rng != null else scores.find(best)
	result["score"] = scores[pick]
	result["move"] = moves[pick]
	return result
