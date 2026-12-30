extends RefCounted
## Lines of sight for Ten Pair Table, pure and UI-free. Tile i sits at column i % COLS and row
## i / COLS. path() gives the drawn line that joins a legal pair, in cell units (x = column,
## y = row, tile centres at whole numbers). blockers() names the live tiles that cut a straight
## line between two tiles that share a row, column or diagonal. Inputs are never changed.

const R = preload("res://scripts/rules.gd")


## Segments [from, to] joining a legal pair, lowest tile first. Prefers a row, then a column,
## then a diagonal, then the reading-order wrap over row ends. Returns [] for invalid indexes,
## equal tiles, a cleared tile, digits that do not match, or when no shape is clear.
static func path(cells: Array, a: int, b: int) -> Array:
	if not _live_pair(cells, a, b) or not R.matches(cells[a], cells[b]):
		return []
	var lo := mini(a, b)
	var hi := maxi(a, b)
	var ca := _cell(lo)
	var cb := _cell(hi)
	var step := _step(ca, cb)
	if step != Vector2i.ZERO and _all_clear(cells, _between(ca, step, _steps(ca, cb))):
		return [[Vector2(ca), Vector2(cb)]]
	if cb.y == ca.y:
		return []
	for i in range(lo + 1, hi):
		if cells[i] != 0:
			return []
	var segs: Array = [[Vector2(ca), Vector2(R.COLS - 1 + 0.5, ca.y)]]
	for r in range(ca.y + 1, cb.y):
		segs.append([Vector2(-0.5, r), Vector2(R.COLS - 0.5, r)])
	segs.append([Vector2(-0.5, cb.y), Vector2(cb)])
	return segs


## Indexes (ascending) of the live tiles strictly between two live tiles that share a row,
## column or diagonal. [] when the tiles are not aligned, invalid, or nothing lies between.
static func blockers(cells: Array, a: int, b: int) -> Array:
	if not _live_pair(cells, a, b):
		return []
	var lo := mini(a, b)
	var hi := maxi(a, b)
	var ca := _cell(lo)
	var cb := _cell(hi)
	var step := _step(ca, cb)
	if step == Vector2i.ZERO:
		return []
	var out: Array = []
	for i in _between(ca, step, _steps(ca, cb)):
		if cells[i] != 0:
			out.append(i)
	return out


## True when two tile indexes share a row, a column or a diagonal.
static func aligned(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0:
		return false
	return _step(_cell(mini(a, b)), _cell(maxi(a, b))) != Vector2i.ZERO


static func _live_pair(cells: Array, a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= cells.size() or b >= cells.size():
		return false
	return cells[a] != 0 and cells[b] != 0


static func _cell(i: int) -> Vector2i:
	return Vector2i(i % R.COLS, i / R.COLS)


static func _index(c: Vector2i) -> int:
	return c.y * R.COLS + c.x


## Unit step from ca towards cb along a row, column or diagonal; (0, 0) when not aligned.
static func _step(ca: Vector2i, cb: Vector2i) -> Vector2i:
	var d := cb - ca
	if d == Vector2i.ZERO:
		return Vector2i.ZERO
	if d.x == 0 or d.y == 0 or absi(d.x) == absi(d.y):
		return Vector2i(signi(d.x), signi(d.y))
	return Vector2i.ZERO


static func _steps(ca: Vector2i, cb: Vector2i) -> int:
	return maxi(absi(cb.x - ca.x), absi(cb.y - ca.y))


## Indexes strictly between ca and ca + step * n, in order from ca.
static func _between(ca: Vector2i, step: Vector2i, n: int) -> Array:
	var out: Array = []
	for k in range(1, n):
		out.append(_index(ca + step * k))
	return out


static func _all_clear(cells: Array, idxs: Array) -> bool:
	for i in idxs:
		if cells[i] != 0:
			return false
	return true
