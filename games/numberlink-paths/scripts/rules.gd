extends RefCounted
## Connect the numbers: every line joins its two stops, no square holds two tracks, and every square
## has one. A line grows from both stops: `lines[k]` is [arm from stop A, arm from stop B], each a
## list of squares that begins with its stop. When the arms meet, the first holds the whole line and
## the second is []. Nothing here changes what it is given.


static func blank(level: Dictionary) -> Array:
	return level["stops"].map(func(pair: Array) -> Array: return [[pair[0]], [pair[1]]])


static func is_joined(line: Array) -> bool:
	return line[1].is_empty()


static func joined_count(lines: Array) -> int:
	return lines.filter(is_joined).size()


static func adjacent(level: Dictionary, a: int, b: int) -> bool:
	var w: int = level["w"]
	return absi(a % w - b % w) + absi(a / w - b / w) == 1


## Up, right, down, left, without what is off the board.
static func near(level: Dictionary, cell: int) -> Array:
	return level["near"][cell]


## For every square the line on it, or -1.
static func owners(level: Dictionary, lines: Array) -> PackedInt32Array:
	var at := PackedInt32Array()
	at.resize(int(level["w"]) * int(level["h"]))
	at.fill(-1)
	for k in lines.size():
		for arm in lines[k]:
			for cell in arm:
				at[cell] = k
	return at


static func used(lines: Array) -> int:
	var total := 0
	for line in lines:
		total += line[0].size() + line[1].size()
	return total


static func complete(level: Dictionary, lines: Array) -> bool:
	return joined_count(lines) == lines.size() and used(lines) == int(level["w"]) * int(level["h"])


## What a finger takes hold of: {"line", "arm", "path"}, or {} on an empty square. In the middle of a
## track it holds the part back to the stop.
static func grab(lines: Array, cell: int) -> Dictionary:
	for k in lines.size():
		if is_joined(lines[k]) and cell == lines[k][0][-1]:
			return {"line": k, "arm": 1, "path": [cell]}
		for arm in 2:
			var at: int = lines[k][arm].find(cell)
			if at >= 0:
				return {"line": k, "arm": arm, "path": lines[k][arm].slice(0, at + 1)}
	return {}


## The other end of a line as it lies while one arm is drawn anew.
static func _other(lines: Array, k: int, arm: int) -> Array:
	if is_joined(lines[k]):
		return [lines[k][0][-1]] if arm == 0 else [lines[k][0][0]]
	return lines[k][1 - arm]


## The drawn path after the finger has come to `cell`: longer, shorter (sliding back) or the same.
static func extend(level: Dictionary, lines: Array, k: int, arm: int, path: Array, cell: int) -> Array:
	var at := path.find(cell)
	if at >= 0:
		return path.slice(0, at + 1)
	var last: int = path[-1]
	if path.size() > 1 and last in _other(lines, k, arm):
		return path  # the line is joined
	if adjacent(level, last, cell):
		return path if _is_foreign_stop(level, k, cell) else path + [cell]
	var w: int = level["w"]
	if absi(last % w - cell % w) != 1 or absi(last / w - cell / w) != 1:
		return path
	# A finger that cuts a corner: go round it by the free square, if there is one.
	var at_owner := owners(level, lines)
	var corners := [last / w * w + cell % w, cell / w * w + last % w]
	corners.sort_custom(func(a: int, b: int) -> bool: return at_owner[a] < 0 and at_owner[b] >= 0)
	for corner in corners:
		if not _is_foreign_stop(level, k, corner) and not corner in path and not corner in _other(lines, k, arm):
			return path + [corner] if _is_foreign_stop(level, k, cell) else path + [corner, cell]
	return path


static func _is_foreign_stop(level: Dictionary, k: int, cell: int) -> bool:
	var owner: int = level["stop_at"].get(cell, -1)
	return owner >= 0 and owner != k


## All lines with one arm replaced by `path`. Tracks in the way are cut; both their ends stay.
static func draw(level: Dictionary, lines: Array, k: int, arm: int, path: Array) -> Array:
	var out := lines.duplicate()
	for j in lines.size():
		if j != k:
			out[j] = _cut(lines[j], path)
	var rest := _other(lines, k, arm)
	var meets := rest.find(path[-1]) if path.size() > 1 else -1
	if meets >= 0:
		var back := rest.slice(0, meets)
		back.reverse()
		var whole: Array = path + back
		if arm == 1:
			whole.reverse()
		out[k] = [whole, []]
	else:
		out[k] = [path.duplicate(), rest.duplicate()] if arm == 0 else [rest.duplicate(), path.duplicate()]
	return out


static func _cut(line: Array, path: Array) -> Array:
	var hits: Array = range(line[0].size()).filter(func(i: int) -> bool: return line[0][i] in path)
	if is_joined(line):
		if hits.is_empty():
			return line
		var tail: Array = line[0].slice(hits[-1] + 1)
		tail.reverse()
		return [line[0].slice(0, hits[0]), tail]
	var others: Array = range(line[1].size()).filter(func(i: int) -> bool: return line[1][i] in path)
	return [line[0] if hits.is_empty() else line[0].slice(0, hits[0]), line[1] if others.is_empty() else line[1].slice(0, others[0])]


## The squares from the end of an arm straight to `cell`, [] when something is in the way.
static func straight(level: Dictionary, lines: Array, k: int, arm: int, cell: int) -> Array:
	var w: int = level["w"]
	var path: Array = lines[k][arm]
	var from := Vector2i(path[-1] % w, path[-1] / w)
	var to := Vector2i(cell % w, cell / w)
	if (from.x != to.x) == (from.y != to.y):
		return []
	var way := (to - from).sign()
	var at := owners(level, lines)
	var out := path.duplicate()
	while from != to:
		from += way
		var c := from.y * w + from.x
		var meets: bool = from == to and at[c] == k and c in _other(lines, k, arm)
		if at[c] >= 0 and not meets:
			return []
		out.append(c)
	return out


## Reads a saved game: whole numbers, arms that begin at their stops and go from square to square,
## no square twice. Returns [] when anything is wrong.
static func checked(level: Dictionary, raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY or raw.size() != level["stops"].size():
		return []
	var out: Array = []
	var seen := {}
	var count: int = level["w"] * level["h"]
	for k in raw.size():
		if typeof(raw[k]) != TYPE_ARRAY or raw[k].size() != 2:
			return []
		var line: Array = []
		for arm in 2:
			if typeof(raw[k][arm]) != TYPE_ARRAY:
				return []
			var cells: Array = []
			for value in raw[k][arm]:
				if not typeof(value) in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value != floorf(value) or value < 0 or value >= count:
					return []
				var cell := int(value)
				if seen.has(cell) or not cells.is_empty() and not adjacent(level, cells[-1], cell):
					return []
				if not cells.is_empty() and level["stop_at"].has(cell) and not (arm == 0 and cell == level["stops"][k][1]):
					return []
				seen[cell] = true
				cells.append(cell)
			line.append(cells)
		var whole: bool = not line[0].is_empty() and line[0][0] == level["stops"][k][0]
		var ends: bool = whole and (line[0][-1] == level["stops"][k][1] if line[1].is_empty() else line[1][0] == level["stops"][k][1])
		if not ends or not line[1].is_empty() and line[0].has(level["stops"][k][1]):
			return []
		out.append(line)
	return out
