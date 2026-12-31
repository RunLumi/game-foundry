extends RefCounted
## The rules, without a screen: one queen in every row, column and colored region of an n x n
## board, and no two queens touch, not even at a corner. entries: 0 empty, 1 queen, 2 cross.

const QUEEN := 1
const CROSS := 2
const SMALLEST := 5
const LARGEST := 9


static func side(level: Dictionary) -> int:
	return int(level.get("size", 0))


static func blank(level: Dictionary) -> Array:
	var entries: Array = []
	entries.resize(side(level) * side(level))
	entries.fill(0)
	return entries


static func valid_entries(level: Dictionary, raw: Variant) -> bool:
	var total := side(level) * side(level)
	if total <= 0 or typeof(raw) != TYPE_ARRAY or raw.size() != total:
		return false
	for value in raw:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var number := float(value)
		if not is_finite(number) or floorf(number) != number or number < 0.0 or number > 2.0:
			return false
	return true


static func neighbors(index: int, n: int) -> Array:
	var out: Array = []
	var r := index / n
	var c := index % n
	if r > 0:
		out.append(index - n)
	if r < n - 1:
		out.append(index + n)
	if c > 0:
		out.append(index - 1)
	if c < n - 1:
		out.append(index + 1)
	return out


## n regions, each in one piece.
static func valid_level(level: Dictionary) -> bool:
	var n := side(level)
	var regions: Variant = level.get("regions")
	if n < SMALLEST or n > LARGEST or typeof(regions) != TYPE_ARRAY or regions.size() != n * n:
		return false
	for value in regions:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or int(value) < 0 or int(value) >= n:
			return false
	for id in n:
		var members := range(n * n).filter(func(i: int) -> bool: return int(regions[i]) == id)
		if members.is_empty():
			return false
		var visited := {}
		var stack: Array = [members[0]]
		while not stack.is_empty():
			var node: int = stack.pop_back()
			if visited.has(node):
				continue
			visited[node] = true
			for nearby in neighbors(node, n):
				if int(regions[nearby]) == id and not visited.has(nearby):
					stack.append(nearby)
		if visited.size() != members.size():
			return false
	return true


static func stars(entries: Array) -> Array:
	return range(entries.size()).filter(func(i: int) -> bool: return int(entries[i]) == QUEEN)


static func touching(a: int, b: int, n: int) -> bool:
	return absi(a / n - b / n) <= 1 and absi(a % n - b % n) <= 1


## Why two queens cannot both stand: "row", "column", "region", "touch", or "" when they can.
static func clash_kind(level: Dictionary, a: int, b: int) -> String:
	var n := side(level)
	if a / n == b / n:
		return "row"
	if a % n == b % n:
		return "column"
	if int(level["regions"][a]) == int(level["regions"][b]):
		return "region"
	return "touch" if touching(a, b, n) else ""


## Every pair of queens that cannot both stand: [[a, b, kind], ...] in reading order.
static func clashes(level: Dictionary, entries: Array) -> Array:
	var chosen := stars(entries)
	var out: Array = []
	for i in chosen.size():
		for j in range(i + 1, chosen.size()):
			var kind := clash_kind(level, chosen[i], chosen[j])
			if kind != "":
				out.append([chosen[i], chosen[j], kind])
	return out


static func complete(level: Dictionary, entries: Array) -> bool:
	return valid_entries(level, entries) and stars(entries).size() == side(level) and clashes(level, entries).is_empty()


## Squares that a queen on the board rules out: its row, column, region and the squares around it.
static func ruled_out(level: Dictionary, entries: Array) -> Dictionary:
	var out := {}
	var chosen := stars(entries)
	for i in entries.size():
		for queen in chosen:
			if i != queen and clash_kind(level, i, queen) != "":
				out[i] = true
				break
	return out


static func count_solutions(level: Dictionary, limit: int = 2) -> int:
	if not valid_level(level):
		return 0
	return _search(level["regions"], side(level), 0, 0, 0, -9, limit)


static func _search(regions: Array, n: int, row: int, cols: int, regs: int, before: int, limit: int) -> int:
	if row == n:
		return 1
	var found := 0
	for c in n:
		var g := int(regions[row * n + c])
		if (cols >> c) & 1 or (regs >> g) & 1 or absi(before - c) <= 1:
			continue
		found += _search(regions, n, row + 1, cols | (1 << c), regs | (1 << g), c, limit - found)
		if found >= limit:
			break
	return found
