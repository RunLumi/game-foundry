extends RefCounted
## Sliding tiles as pure rules. A board has side n; a cell is row * n + column. `entries` holds the
## tile in each cell, 0 is the gap. Nothing here changes an argument.


static func valid(n: int, entries: Variant) -> bool:
	if typeof(entries) != TYPE_ARRAY or entries.size() != n * n:
		return false
	var seen := {}
	for value in entries:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var number := float(value)
		if not is_finite(number) or floorf(number) != number or number < 0.0 or number >= n * n:
			return false
		seen[int(number)] = true
	return seen.size() == n * n


## The cells that move when `cell` is pushed toward the gap, the one next to the gap first and
## `cell` last. Empty when `cell` is the gap or not in line with it.
static func line(n: int, entries: Array, cell: int) -> Array:
	var gap := entries.find(0)
	if cell < 0 or cell >= n * n or cell == gap:
		return []
	var step := 0
	if cell / n == gap / n:
		step = signi(cell - gap)
	elif cell % n == gap % n:
		step = signi(cell - gap) * n
	else:
		return []
	return range(gap + step, cell + step, step)


## The board after that push: every tile of the line moves one cell, the gap ends at `cell`.
static func push(n: int, entries: Array, cell: int) -> Array:
	var moving := line(n, entries, cell)
	if moving.is_empty():
		return []
	var out := entries.duplicate()
	var gap := entries.find(0)
	for from in moving:
		out[gap] = entries[from]
		gap = from
	out[gap] = 0
	return out


## Tiles in their place; the gap does not count.
static func home(entries: Array, goal: Array) -> int:
	return range(entries.size()).filter(func(i: int) -> bool:
		return int(entries[i]) != 0 and int(entries[i]) == int(goal[i])).size()


static func complete(entries: Array, goal: Array) -> bool:
	return not entries.is_empty() and entries == goal


## Every slide swaps the gap with one neighbor, so the parity of the order and the distance of the
## gap from its place always change together.
static func solvable(n: int, entries: Array, goal: Array) -> bool:
	var place := {}
	for i in goal.size():
		place[int(goal[i])] = i
	var order: Array = entries.map(func(v: Variant) -> int: return place[int(v)])
	var odd := false
	for i in order.size():
		while order[i] != i:
			var at: int = order[i]
			order[i] = order[at]
			order[at] = at
			odd = not odd
	var gap := entries.find(0)
	var to: int = place[0]
	return odd == ((absi(gap / n - to / n) + absi(gap % n - to % n)) % 2 == 1)
