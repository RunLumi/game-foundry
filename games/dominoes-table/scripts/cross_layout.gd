extends RefCounted
## Where the tiles of an All Fives round lie: the spinner in the middle and up to four arms.
## Each arm runs outward, turns at the edge of the panel and comes back one lane further out,
## always turning the same way, so every arm keeps to its own quarter and arms never cross.
## Pure geometry, used by board.gd and by tests/test_cross_layout.gd.

const MAX_S := 38
const MIN_S := 15
## Only on a panel squeezed by a long hand and large text; board.gd keeps it from getting smaller.
const LEAST_S := 10
## Where the middle tile may stand, as shares of the panel: the centre first, then further out,
## so that one long arm gets more room and the tiles stay large.
const SPOTS := [0.5, 0.38, 0.62, 0.26, 0.74]
const DIRS := {"r": [Vector2.RIGHT, Vector2.DOWN], "d": [Vector2.DOWN, Vector2.LEFT],
	"l": [Vector2.LEFT, Vector2.UP], "u": [Vector2.UP, Vector2.RIGHT]}


static func gap(s: float) -> float:
	return maxf(3.0, roundf(s * 0.12))


const R = preload("res://scripts/rules.gd")


## The arms of a round for plan(): the middle tile is the spinner, or the first tile of the
## line until a double is played. "mid" is its place in the chain.
static func counts_of(st: Dictionary) -> Dictionary:
	var chain: Array = st["chain"]
	var sp := R.spinner(st)
	var mid := 0
	for i in chain.size():
		if int(chain[i]["t"]) == sp:
			mid = i
	var counts := {"l": mid, "r": chain.size() - 1 - mid}
	if R.arms_open(st):
		counts["u"] = (R.arms(st)["u"] as Array).size()
		counts["d"] = (R.arms(st)["d"] as Array).size()
	return {"counts": counts, "spin": sp >= 0, "mid": mid}


## `counts` maps each open arm ("l", "r", and "u", "d" once open) to its number of tiles, the
## middle tile not counted; `spin` says the middle tile is the spinner (it stands upright).
## Returns {"s", "mid": Rect2, "arms": {end: {"tiles": [{"i", "rect", "dir"}], "slot": Rect2,
## "fold": Rect2 or null}}}; "i" is the tile's place on the arm (0 is next to the middle).
## When even the smallest tiles do not fit, the middle of the longest arms is folded away.
static func plan(counts: Dictionary, spin: bool, size: Vector2) -> Dictionary:
	for s in range(MAX_S, MIN_S - 1, -1):
		var out := _at(counts, {}, spin, size, float(s))
		if not out.is_empty():
			return out
	for s in range(MIN_S, LEAST_S - 1, -1):
		var hidden := {}
		for step in 28:
			var longest := ""
			for end in counts:
				if longest == "" or counts[end] - hidden.get(end, 0) > counts[longest] - hidden.get(longest, 0):
					longest = end
			if counts[longest] - hidden.get(longest, 0) <= 1:
				break  # every arm is down to its last tile
			hidden[longest] = hidden.get(longest, 0) + 1
			var folded := _at(counts, hidden, spin, size, float(s))
			if not folded.is_empty():
				return folded
	return _at(counts, {}, spin, Vector2(4000, 4000), float(MIN_S))


static func _at(counts: Dictionary, hidden: Dictionary, spin: bool, size: Vector2, s: float) -> Dictionary:
	var mid := Vector2(s, 2.0 * s) if spin else Vector2(2.0 * s, s)
	for far in SPOTS.size():
		# Nearest to the centre first: both shares come from the first `far` + 1 spots.
		for i in far + 1:
			for j in far + 1:
				if i < far and j < far:
					continue
				var at := (size * Vector2(SPOTS[i], SPOTS[j])).round()
				var out := {"s": s, "mid": Rect2(at - mid / 2.0, mid), "arms": {}}
				if not Rect2(Vector2.ZERO, size).encloses(out["mid"]):
					continue
				for end in counts:
					var arm := _arm(end, counts[end], hidden.get(end, 0), counts.has("u"), spin, at, size, s)
					if arm.is_empty():
						break
					out["arms"][end] = arm
				if out["arms"].size() == counts.size():
					return out
	return {}


static func _room(at: Vector2, size: Vector2, way: Vector2) -> float:
	if way.x != 0.0:
		return size.x - at.x if way.x > 0.0 else at.x
	return size.y - at.y if way.y > 0.0 else at.y


static func _arm(end: String, n: int, hide: int, quarters: bool, spin: bool, at: Vector2, size: Vector2, s: float) -> Dictionary:
	var g := gap(s)
	var along: Vector2 = DIRS[end][0]
	var aside: Vector2 = DIRS[end][1]
	var flat: bool = end in ["l", "r"]
	var reach := _room(at, size, along)  # how far the arm may run outward
	var depth := _room(at, size, aside)  # how far its lanes may spread
	var start := (s / 2.0 if spin else s) if flat else s
	# With four arms a lane stops short of the next arm; with two it may cross the middle.
	var inner := s / 2.0 + 2.0 * g if quarters else -_room(at, size, -along)
	var first_lane := maxf(1.4 * s, (s if spin else s / 2.0) + s / 2.0 + 2.0 * g)
	var items: Array = []
	for i in n:
		if hide > 0 and i >= 1 and i <= hide:
			if i == 1:
				items.append({"i": -1, "len": s})
			continue
		items.append({"i": i, "len": 2.0 * s})
	items.append({"i": -2, "len": s})
	var out := {"tiles": [], "slot": Rect2(), "fold": null}
	var lane := 0
	var side := 0.0
	var way := 1.0
	var u := start + g
	for item in items:
		var length: float = item["len"]
		var to := u + way * length
		if (way > 0.0 and to > reach) or (way < 0.0 and to < inner):
			# The next lane starts level with the edge of the last tile, running back.
			u -= way * g
			lane += 1
			side = first_lane + (lane - 1) * 1.4 * s
			way = -way
			to = u + way * length
			if (way > 0.0 and to > reach) or (way < 0.0 and to < inner):
				return {}
		if side + s / 2.0 > depth:
			return {}
		var a := at + along * u + aside * (side - s / 2.0)
		var b := at + along * to + aside * (side + s / 2.0)
		var rect := Rect2(a, Vector2.ZERO).expand(b)
		if item["i"] == -2:
			out["slot"] = rect
		elif item["i"] == -1:
			out["fold"] = rect
		else:
			out["tiles"].append({"i": item["i"], "rect": rect, "dir": along * way})
		out["dir"] = along * way
		u = to + way * g
	return out
