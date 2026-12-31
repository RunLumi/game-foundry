extends RefCounted
## One line through every tube. A path is the list of dots the finger has met. A plain line is lit
## once, a one-way line only along its arrow, a double line twice. Pure: no scene, no saved state.
## tools/levelgen/one_path_books.py holds the same rules.

const PLAIN := 0
const ONE_WAY := 1
const TWICE := 2


## How often each line is still to be lit after `path`.
static func left(level: Dictionary, path: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for edge in level["edges"]:
		out.append(2 if edge[2] == TWICE else 1)
	for k in range(1, path.size()):
		out[line(level, path[k - 1], path[k])] -= 1
	return out


## The number of the line one can take from a dot to another, -1 when there is none.
static func line(level: Dictionary, from: int, to: int) -> int:
	for way in level["near"][from]:
		if way[1] == to:
			return way[0]
	return -1


## Why the path cannot go on to a dot: "" when it can, else "none", "against" or "lit".
static func barred(level: Dictionary, rest: PackedInt32Array, from: int, to: int) -> String:
	var number := line(level, from, to)
	if number >= 0:
		return "" if rest[number] > 0 else "lit"
	return "against" if line(level, to, from) >= 0 else "none"


## The lines still free at a dot, as [line, dot].
static func ways(level: Dictionary, rest: PackedInt32Array, at: int) -> Array:
	return level["near"][at].filter(func(way: Array) -> bool: return rest[way[0]] > 0)


static func total(level: Dictionary) -> int:
	return Array(left(level, [])).reduce(func(sum: int, n: int) -> int: return sum + n, 0)


static func complete(level: Dictionary, path: Array) -> bool:
	return path.size() == total(level) + 1


## A path as a save may hold it: every step along a line that was still free.
static func valid_path(level: Dictionary, raw: Variant) -> bool:
	if not raw is Array or raw.size() > total(level) + 1:
		return false
	for value in raw:
		if not (value is int or value is float) or value != floorf(value) or value < 0 or value >= level["points"].size():
			return false
	var rest := left(level, [])
	for k in range(1, raw.size()):
		var number := line(level, int(raw[k - 1]), int(raw[k]))
		if number < 0 or rest[number] == 0:
			return false
		rest[number] -= 1
	return true


static func odd_dots(level: Dictionary) -> Array:
	var count := {}
	for edge in level["edges"]:
		for v in [edge[0], edge[1]]:
			count[v] = int(count.get(v, 0)) + (2 if edge[2] == TWICE else 1)
	return count.keys().filter(func(v: int) -> bool: return count[v] % 2 == 1)


static func starts(level: Dictionary) -> Array:
	return range(level["points"].size()).filter(func(v: int) -> bool: return can_finish(level, [v]))


## True when the rest can be lit from where the path stands. Exact, without trying paths out: the
## rest must hang together, at most two dots may be odd (one of them here), and the free lines must
## have directions that let as many lines into every dot as out of it.
static func can_finish(level: Dictionary, path: Array) -> bool:
	if path.is_empty():
		return true
	var rest := left(level, path)
	var at: int = path[-1]
	var count := {}
	var over := {}  # lines out minus lines in
	var free := {}  # free[a][b]: lines drawn a to b for now that may be turned round
	for i in rest.size():
		var edge: Array = level["edges"][i]
		for pass_number in rest[i]:
			for v in [edge[0], edge[1]]:
				count[v] = int(count.get(v, 0)) + 1
			over[edge[0]] = int(over.get(edge[0], 0)) + 1
			over[edge[1]] = int(over.get(edge[1], 0)) - 1
			if edge[2] != ONE_WAY:
				_add(free, edge[0], edge[1], 1)
	if count.is_empty():
		return true
	if not count.has(at) or reached(level, rest, at).size() != count.size():
		return false
	var odd := count.keys().filter(func(v: int) -> bool: return count[v] % 2 == 1)
	if odd.size() > 2 or (not odd.is_empty() and not odd.has(at)):
		return false
	if not odd.is_empty():
		over[at] -= 1
		over[odd[1] if odd[0] == at else odd[0]] += 1
	while true:
		var from := -1
		for v in over:
			if over[v] > 0:
				from = v
				break
		if from < 0:
			return true
		var chain := _to_need(free, over, from)
		if chain.is_empty():
			return false
		for k in range(1, chain.size()):
			_add(free, chain[k - 1], chain[k], -1)
			_add(free, chain[k], chain[k - 1], 1)
		over[from] -= 2
		over[chain[-1]] += 2
	return false


## The dots joined to `at` by lines that are still to be lit, whatever their direction.
static func reached(level: Dictionary, rest: PackedInt32Array, at: int) -> Dictionary:
	var seen := {at: true}
	var grew := true
	while grew:
		grew = false
		for i in rest.size():
			var edge: Array = level["edges"][i]
			if rest[i] > 0 and seen.has(edge[0]) != seen.has(edge[1]):
				seen[edge[0]] = true
				seen[edge[1]] = true
				grew = true
	return seen


static func _add(free: Dictionary, a: int, b: int, n: int) -> void:
	if not free.has(a):
		free[a] = {}
	free[a][b] = int(free[a].get(b, 0)) + n


## A chain of lines that may be turned, from a dot with too many lines out to one with too few.
static func _to_need(free: Dictionary, over: Dictionary, from: int) -> Array:
	var back := {from: -1}
	var queue := [from]
	while not queue.is_empty():
		var v: int = queue.pop_front()
		for w in free.get(v, {}):
			if free[v][w] <= 0 or back.has(w):
				continue
			back[w] = v
			if over.get(w, 0) < 0:
				var chain := [w]
				while back[chain[0]] != -1:
					chain.push_front(back[chain[0]])
				return chain
			queue.append(w)
	return []
