extends RefCounted
## Milestone marks for finished games. Pure helpers, no scene or save state.

const MARKS := [1, 10, 25, 50, 100, 250]


## The largest mark passed by a step that takes the count from before to after, else 0.
static func reached(before: int, after: int) -> int:
	var best := 0
	for m in MARKS:
		if before < m and m <= after:
			best = m
	return best


## Every mark a player with this many finished games has earned, lowest first.
static func earned(n: int) -> Array:
	var out: Array = []
	for m in MARKS:
		if m <= n:
			out.append(m)
	return out


## One bird per earned mark.
static func birds(n: int) -> int:
	return earned(n).size()
