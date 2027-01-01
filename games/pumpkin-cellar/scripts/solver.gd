extends RefCounted
## Looks through every position that can still come, pushes first, so the first end it finds has the fewest pushes.
## The gardens are chosen so that there are never more than about 16,000 of them; it runs in a worker thread.
## The hint comes from here. It is always true: what it advises has been played to the end.

const Garden = preload("res://scripts/garden.gd")
const CAP := 60000


## {"found": bool, "way": [[square, direction], ...], "seen": how many positions}
static func solve(g: Dictionary, boxes: int, man: int) -> Dictionary:
	var ground: int = g["floor"]
	var goals: int = g["goals"]
	var live: int = g["live"]
	if boxes == goals:
		return {"found": true, "way": [], "seen": 1}
	if boxes & ~live or Garden.stuck(g, boxes):
		return {"found": false, "way": [], "seen": 1}
	var first := Garden._first
	var last := Garden._last
	var where := PackedInt64Array([boxes])
	var who := PackedInt64Array([man])
	var from := PackedInt32Array([-1])
	var ways := PackedInt32Array([0])
	var seen := {boxes: Garden.flood(man, ground & ~boxes)}
	var i := 0
	while i < where.size() and i < CAP:
		var now := where[i]
		var free := ground & ~now
		var can := Garden.flood(who[i], free)
		var room := live & ~now
		for d in 4:
			var c := 0
			match d:
				0: c = ((can & ~last) << 1) & now & ((room & ~first) >> 1)
				1: c = ((can << 7) & Garden.ALL) & now & (room >> 7)
				2: c = ((can & ~first) >> 1) & now & ((room & ~last) << 1)
				3: c = (can >> 7) & now & ((room << 7) & Garden.ALL)
			while c:
				var b := c & -c
				c ^= b
				var then := (now ^ b) | Garden.go(b, d)
				var known: int = seen.get(then, 0)
				if known & b:
					continue
				seen[then] = known | Garden.flood(b, ground & ~then)
				where.append(then)
				who.append(b)
				from.append(i)
				ways.append(d)
				if then == goals:
					return {"found": true, "way": _way(where, from, ways, who), "seen": where.size()}
		i += 1
	return {"found": false, "way": [], "seen": where.size()}


static func _way(where: PackedInt64Array, from: PackedInt32Array, ways: PackedInt32Array, who: PackedInt64Array) -> Array:
	var out := []
	var k := where.size() - 1
	while from[k] >= 0:
		out.push_front([who[k], ways[k]])  # after a push the badger stands where the pumpkin was
		k = from[k]
	return out


## What to do next. {"do": "roll", "from", "to", "pushes"}: a trip after which the garden can still be finished, also
## when the player rolls it there by hand. {"do": "back", "steps"}: it cannot be finished any more; so many steps back
## it could. `past`: earlier positions [boxes, man], oldest first; the first of all can always be finished.
static func advise(g: Dictionary, boxes: int, man: int, past: Array) -> Dictionary:
	var now := solve(g, boxes, man)
	if not now["found"]:
		# After Start over the history begins anew, so look only behind the latest beginning: from there on a garden
		# that is lost stays lost.
		var lo := 0
		for k in past.size():
			if past[k][0] == g["start"] and Garden.reach(g, past[k][0], past[k][1]) & g["man"]:
				lo = k
		var hi := past.size()  # past[lo] can be finished, `hi` cannot
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if solve(g, past[mid][0], past[mid][1])["found"]:
				lo = mid
			else:
				hi = mid
		return {"do": "back", "steps": past.size() - lo}
	var way: Array = now["way"]
	if way.is_empty():
		return {"do": "none"}
	var start: int = way[0][0]
	var n := 1
	while n < way.size() and way[n][0] == Garden.go(way[n - 1][0], way[n - 1][1]):
		n += 1
	var by_hand := Garden.trips(g, boxes, man, start)
	while n > 1:
		var to := Garden.go(way[n - 1][0], way[n - 1][1])
		if to != start and by_hand.has(to):
			var end := Garden.perform(g, boxes, man, by_hand[to])
			if solve(g, end["boxes"], end["man"])["found"]:
				return {"do": "roll", "from": start, "to": to, "pushes": by_hand[to]}
		n -= 1
	return {"do": "roll", "from": start, "to": Garden.go(start, way[0][1]), "pushes": [way[0]]}
