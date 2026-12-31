extends RefCounted
## Which piece of wood each cage is cut from, and how its grain runs. Two cages that touch never
## share a wood (five woods are enough), so a cage reads as one piece without any outline.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const TEXELS := 128
const TILE := 8  # squares along one side of a texture

static var _sheets: Array = []


static func sheets() -> Array:
	if _sheets.is_empty():
		for wood in P.WOODS:
			_sheets.append(load("res://assets/wood/%s.webp" % wood))
	return _sheets


## Per cage {"wood", "across" (grain runs up and down), "from" (offset into the texture)}.
static func cut(p: Dictionary) -> Array:
	var cells := R.cage_cells(p)
	var near: Array = []
	for _k in cells.size():
		near.append({})
	for i in R.CELLS if not cells.is_empty() else 0:
		for n in R.neighbours(i):
			if int(p["cage"][i]) != int(p["cage"][n]):
				near[int(p["cage"][i])][int(p["cage"][n])] = true
	var wood := PackedInt32Array()
	wood.resize(cells.size())
	wood.fill(-1)
	_paint(near, wood, [200000])
	var out: Array = []
	for k in cells.size():
		var rows := {}
		var cols := {}
		for c in cells[k]:
			rows[R.row(c)] = true
			cols[R.col(c)] = true
		var tall := rows.size() > cols.size() or (rows.size() == cols.size() and k % 2 == 1)
		out.append({"wood": maxi(wood[k], 0), "across": tall, "from": Vector2i((k * 5 + 3) % TILE, (k * 3 + 1) % TILE)})
	return out


## Colors the most hemmed-in cage first and steps back when it runs out of woods.
static func _paint(near: Array, wood: PackedInt32Array, fuel: Array) -> bool:
	var best := -1
	var best_score := -1
	for k in wood.size():
		if wood[k] >= 0:
			continue
		var used := {}
		for n in near[k]:
			if wood[n] >= 0:
				used[wood[n]] = true
		var score: int = used.size() * 100 + near[k].size()
		if score > best_score:
			best_score = score
			best = k
	if best < 0:
		return true
	fuel[0] -= 1
	var count := PackedInt32Array([0, 0, 0, 0, 0])
	for w in wood:
		if w >= 0:
			count[w] += 1
	var order := range(5)
	order.sort_custom(func(a: int, b: int) -> bool: return count[a] * 5 + a < count[b] * 5 + b)
	for w in order:
		if near[best].keys().any(func(n: int) -> bool: return wood[n] == w):
			continue
		wood[best] = w
		if _paint(near, wood, fuel):
			return true
		wood[best] = -1
		if fuel[0] <= 0:
			return false
	return false
