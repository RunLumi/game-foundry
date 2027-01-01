extends RefCounted
## Kropki with every dot shown, played by swapping. Each row always holds the numbers 1 to n, each
## once; what is left to reach: no number twice in a column, and every pair of neighbors true to its
## mark: "w" (pearl) one apart, "b" (jet) one is double the other, "." (no dot) neither of them.
## 1 beside 2 fits a pearl and a jet, and shows one of the two.
##
## A board: {"size", "edges": [[a, b, dot], ...], "around": {cell: [[other, dot], ...]},
## "tied": {cell: number}, "start": [numbers]}. `entries` is the number in every place.

const LARGEST := 7


static func same_line(a: int, b: int, n: int) -> bool:
	return a / n == b / n or a % n == b % n


## Every row, then every column, as cells.
static func lines(n: int) -> Array:
	var out: Array = []
	for r in n:
		out.append(range(r * n, r * n + n))
	for c in n:
		out.append(range(c, n * n, n))
	return out


static func fits(dot: String, a: int, b: int) -> bool:
	if a == b:
		return false
	var near := absi(a - b) == 1
	var twice := maxi(a, b) == 2 * mini(a, b)
	match dot:
		"w":
			return near
		"b":
			return twice
	return not near and not twice


## The beads as they hang when the board is opened.
static func blank(level: Dictionary) -> Array:
	return level["start"].duplicate()


static func valid_level(level: Dictionary) -> bool:
	var n: int = level["size"]
	if n < 4 or n > LARGEST or level["edges"].size() != 2 * n * (n - 1):
		return false
	for edge in level["edges"]:
		if not edge[2] in ["w", "b", "."] or not edge[1] - edge[0] in [1, n]:
			return false
	return valid_entries(level, level["start"]) and not complete(level, level["start"])


## Whole rows of 1 to n, tied beads in their places.
static func valid_entries(level: Dictionary, raw: Variant) -> bool:
	var n: int = level["size"]
	if typeof(raw) != TYPE_ARRAY or raw.size() != n * n:
		return false
	for r in n:
		var seen := {}
		for v in raw.slice(r * n, r * n + n):
			if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or float(v) != floorf(float(v)) or v < 1 or v > n:
				return false
			seen[int(v)] = true
		if seen.size() != n:
			return false
	return level["tied"].keys().all(func(c: int) -> bool: return int(raw[c]) == int(level["tied"][c]))


static func pair_ok(edge: Array, entries: Array) -> bool:
	return fits(edge[2], int(entries[edge[0]]), int(entries[edge[1]]))


## The places of the column of `cell` with the same number, without `cell`.
static func twins(level: Dictionary, entries: Array, cell: int) -> Array:
	var n: int = level["size"]
	return range(cell % n, n * n, n).filter(func(o: int) -> bool: return o != cell and entries[o] == entries[cell])


## For every place: true when all pairs around it are right and its number stands once in its column.
static func lit(level: Dictionary, entries: Array) -> Array:
	var out: Array = entries.map(func(_v: int) -> bool: return true)
	for edge in level["edges"]:
		if not pair_ok(edge, entries):
			out[edge[0]] = false
			out[edge[1]] = false
	for cell in out.size():
		if out[cell] and not twins(level, entries, cell).is_empty():
			out[cell] = false
	return out


static func complete(level: Dictionary, entries: Array) -> bool:
	return valid_entries(level, entries) and not lit(level, entries).has(false)


## The fewest swaps from one order of the beads to another, row by row.
static func fewest(level: Dictionary, from: Array, to: Array) -> int:
	var n: int = level["size"]
	var swaps := 0
	for r in n:
		var row := from.slice(r * n, r * n + n)
		for c in n:
			if row[c] != to[r * n + c]:
				row[row.find(to[r * n + c])] = row[c]
				row[c] = to[r * n + c]
				swaps += 1
	return swaps


## Counts answers by plain search, place after place. Knows nothing of logic.gd.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
	var n: int = level["size"]
	var grid: Array = []
	grid.resize(n * n)
	grid.fill(0)
	var back: Array = []  # for each place the pairs with places already filled
	for cell in n * n:
		back.append([])
	for edge in level["edges"]:
		back[edge[1]].append([edge[0], edge[2]])
	return _search(level, back, grid, 0, limit)


static func _search(level: Dictionary, back: Array, grid: Array, cell: int, limit: int) -> int:
	if cell == grid.size():
		return 1
	var n: int = level["size"]
	var found := 0
	for v in range(1, n + 1):
		if level["tied"].get(cell, v) != v:
			continue
		var ok := true
		for c in range(cell - cell % n, cell):
			ok = ok and grid[c] != v
		for c in range(cell % n, cell, n):
			ok = ok and grid[c] != v
		for pair in back[cell]:
			ok = ok and fits(pair[1], grid[pair[0]], v)
		if ok:
			grid[cell] = v
			found += _search(level, back, grid, cell + 1, limit - found)
			if found >= limit:
				break
	grid[cell] = 0
	return found
