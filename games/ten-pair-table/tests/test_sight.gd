extends SceneTree
## Line of sight: hand-made boards for each shape (row, column, both diagonals, wraps with a
## cleared part and over a full cleared row), blockers, invalid input, unchanged inputs, and
## property checks over dealt boards and boards played partway.
const R = preload("res://scripts/rules.gd")
const S = preload("res://scripts/sight.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(50.0)
	watchdog.timeout.connect(func() -> void:
		push_error("sight watchdog")
		quit(1))
	call_deferred("_run")


## COLS wide rows from a compact list of rows (each an Array of digits, padded with 0).
func _grid(rows: Array) -> Array:
	var cells: Array = []
	for row in rows:
		for c in R.COLS:
			cells.append(row[c] if c < row.size() else 0)
	return cells


func _run() -> void:
	_shapes()
	_wraps()
	_blockers()
	_invalid()
	_unchanged()
	_properties()
	print("test_sight: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _shapes() -> void:
	var row := _grid([[5, 5, 1, 2, 3, 4, 6, 8]])
	expect(S.path(row, 0, 1) == [[Vector2(0, 0), Vector2(1, 0)]], "adjacent row tiles join with one segment")
	var gap := _grid([[4, 0, 0, 6, 1, 1, 1, 1]])
	expect(S.path(gap, 0, 3) == [[Vector2(0, 0), Vector2(3, 0)]], "a row joins through cleared tiles")
	var col := _grid([[2, 1, 1, 1, 1, 1, 1, 1], [0, 5, 5, 5, 5, 5, 5, 5], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.path(col, 0, 24) == [[Vector2(0, 0), Vector2(0, 3)]], "a column joins through cleared tiles")
	var dg := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 7, 2, 2, 2, 2, 2, 2], [4, 4, 5, 5, 5, 5, 5, 5]])
	expect(S.path(dg, 0, 9) == [[Vector2(0, 0), Vector2(1, 1)]], "a down-right diagonal joins")
	var dgap := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 0, 2, 2, 2, 2, 2, 2], [4, 4, 7, 5, 5, 5, 5, 5]])
	expect(S.path(dgap, 0, 18) == [[Vector2(0, 0), Vector2(2, 2)]], "a diagonal joins through a cleared tile")
	var dl := _grid([[1, 1, 6, 1, 1, 1, 1, 1], [2, 4, 2, 2, 2, 2, 2, 2]])
	expect(S.path(dl, 2, 9) == [[Vector2(2, 0), Vector2(1, 1)]], "a down-left diagonal joins")


func _wraps() -> void:
	var w := _grid([[1, 2, 3, 4, 5, 6, 7, 2], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.path(w, 7, 8) == [[Vector2(7, 0), Vector2(7.5, 0)], [Vector2(-0.5, 1), Vector2(0, 1)]], "a wrap over one row end (2 + 8)")
	var wgap := _grid([[1, 2, 3, 4, 5, 6, 7, 0], [3, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.path(wgap, 6, 8) == [[Vector2(6, 0), Vector2(7.5, 0)], [Vector2(-0.5, 1), Vector2(0, 1)]], "a wrap with a cleared part of the first row (7 + 3)")
	var wfull := _grid([[1, 2, 3, 4, 5, 6, 7, 2], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.path(wfull, 7, 16) == [[Vector2(7, 0), Vector2(7.5, 0)], [Vector2(-0.5, 1), Vector2(7.5, 1)], [Vector2(-0.5, 2), Vector2(0, 2)]], "a wrap spanning a full cleared row (2 + 8)")
	var wblock := _grid([[1, 2, 3, 4, 5, 6, 7, 2], [1, 8, 1, 1, 1, 1, 1, 1]])
	expect(S.path(wblock, 7, 9) == [], "a live tile in the reading-order gap blocks a wrap")
	var rowblock := _grid([[4, 2, 0, 6, 1, 1, 1, 1]])
	expect(S.path(rowblock, 0, 3) == [], "a live tile in a row blocks it")
	var colb := _grid([[2, 1, 1, 1, 1, 1, 1, 1], [9, 5, 5, 5, 5, 5, 5, 5], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.path(colb, 0, 24) == [], "a live tile in a column blocks it")


func _blockers() -> void:
	var rowb := _grid([[4, 2, 3, 6, 1, 1, 1, 1]])
	expect(S.blockers(rowb, 0, 3) == [1, 2], "row blockers are listed ascending")
	var row := _grid([[5, 5, 1, 2, 3, 4, 6, 8]])
	expect(S.blockers(row, 0, 1) == [], "nothing between means no blockers")
	var colb := _grid([[2, 1, 1, 1, 1, 1, 1, 1], [9, 5, 5, 5, 5, 5, 5, 5], [0, 0, 0, 0, 0, 0, 0, 0], [8, 1, 1, 1, 1, 1, 1, 1]])
	expect(S.blockers(colb, 0, 24) == [8], "a column blocker is found")
	var dblock := _grid([[3, 1, 1, 1, 1, 1, 1, 1], [2, 5, 2, 2, 2, 2, 2, 2], [4, 4, 7, 5, 5, 5, 5, 5]])
	expect(S.blockers(dblock, 0, 18) == [9], "a diagonal blocker is found")
	var g := _grid([[5, 5, 1, 2, 3, 4, 6, 8], [3, 9, 7, 1, 1, 2, 2, 9]])
	expect(S.blockers(g, 0, 10) == [], "tiles that share no line have no blockers")
	expect(S.blockers(g, 0, 2) == [1], "a live tile between two tiles in a row blocks")


func _invalid() -> void:
	var row := _grid([[5, 5, 1, 2, 3, 4, 6, 8]])
	expect(S.path(row, 0, 0) == [], "a tile with itself has no path")
	expect(S.path(row, -1, 3) == [] and S.path(row, 0, 99) == [], "out-of-range indexes have no path")
	expect(S.path(row, 0, 2) == [], "digits that do not match have no path")
	var gap := _grid([[4, 0, 0, 6, 1, 1, 1, 1]])
	expect(S.path(gap, 0, 1) == [], "a cleared tile has no path")
	expect(S.blockers(row, 0, 0) == [] and S.blockers(row, -1, 2) == [] and S.blockers(row, 0, 99) == [], "invalid indexes have no blockers")
	expect(S.blockers(gap, 1, 3) == [], "a cleared tile has no blockers")
	expect(not S.aligned(3, 3) and not S.aligned(-1, 3) and not S.aligned(0, 10) and not S.aligned(0, 15), "unaligned or invalid indexes are not aligned")
	expect(S.aligned(0, 7) and S.aligned(0, 8) and S.aligned(0, 9) and S.aligned(3, 10), "row, column and diagonal are aligned")


func _unchanged() -> void:
	var c := _grid([[4, 2, 0, 6, 1, 1, 1, 1], [9, 1, 1, 1, 1, 1, 1, 1]])
	var before: Array = c.duplicate(true)
	S.path(c, 0, 3)
	S.path(c, 0, 9)
	S.blockers(c, 0, 3)
	S.blockers(c, 0, 9)
	expect(c == before, "path and blockers never change their input")


func _centre(i: int) -> Vector2:
	return Vector2(i % R.COLS, i / R.COLS)


## Whole-number cell indexes strictly between the two ends of one segment.
func _whole_between(p: Vector2, q: Vector2) -> Array:
	var out: Array = []
	var lo_x := minf(p.x, q.x)
	var hi_x := maxf(p.x, q.x)
	if p.y == q.y:
		var r := int(p.y)
		for x in range(int(floor(lo_x)), int(ceil(hi_x)) + 1):
			if float(x) > lo_x and float(x) < hi_x:
				out.append(r * R.COLS + x)
	elif p.x == q.x:
		var c := int(p.x)
		var lo_y := minf(p.y, q.y)
		var hi_y := maxf(p.y, q.y)
		for y in range(int(floor(lo_y)), int(ceil(hi_y)) + 1):
			if float(y) > lo_y and float(y) < hi_y:
				out.append(y * R.COLS + c)
	else:
		var steps := int(absf(q.x - p.x))
		var sx := signf(q.x - p.x)
		var sy := signf(q.y - p.y)
		for k in range(1, steps):
			out.append(int(p.y + sy * k) * R.COLS + int(p.x + sx * k))
	return out


## True when a legal pair's path starts at one tile centre, ends at the other, and every cell
## strictly between along the path is cleared.
func _good_path(cells: Array, a: int, b: int) -> bool:
	var segs: Array = S.path(cells, a, b)
	if segs.is_empty():
		return false
	var ca := _centre(a)
	var cb := _centre(b)
	var start: Vector2 = segs[0][0]
	var end: Vector2 = segs[segs.size() - 1][1]
	if not ((start == ca and end == cb) or (start == cb and end == ca)):
		return false
	for seg in segs:
		for idx in _whole_between(seg[0], seg[1]):
			if idx < 0 or idx >= cells.size() or cells[idx] != 0:
				return false
	return true


## [pairs checked, pairs failing] for one board.
func _check_board(cells: Array) -> Array:
	var checked := 0
	var bad := 0
	for p in R.legal_pairs(cells):
		checked += 1
		if not _good_path(cells, p[0], p[1]):
			bad += 1
	return [checked, bad]


func _properties() -> void:
	var checked := 0
	var bad := 0
	for n in range(1, 201):
		var cells: Array = R.deal(n)["cells"]
		var r := _check_board(cells)
		checked += r[0]
		bad += r[1]
	expect(bad == 0, "every legal pair on 200 dealt boards has a clear path (%d pairs, %d failing)" % [checked, bad])

	var checked_played := 0
	var bad_played := 0
	for n in range(1, 41):
		var st := R.deal(n)
		for k in 10:
			var pairs: Array = R.legal_pairs(st["cells"])
			if pairs.is_empty():
				break
			var nx := R.take(st, pairs[0][0], pairs[0][1])
			if nx.is_empty():
				break
			st = nx
		var r := _check_board(st["cells"])
		checked_played += r[0]
		bad_played += r[1]
	expect(bad_played == 0, "every legal pair on 40 boards played partway has a clear path (%d pairs, %d failing)" % [checked_played, bad_played])

	var blocked_checked := 0
	var bad_blockers := 0
	for n in range(1, 21):
		var cells: Array = R.deal(n)["cells"]
		for i in cells.size():
			for j in range(i + 1, cells.size()):
				if cells[i] == 0 or cells[j] == 0:
					continue
				if S.aligned(i, j) and not R.can_pair(cells, i, j) and R.matches(cells[i], cells[j]):
					blocked_checked += 1
					if S.blockers(cells, i, j).is_empty():
						bad_blockers += 1
	expect(blocked_checked > 0 and bad_blockers == 0, "every aligned, blocked, matching pair has blockers (%d pairs, %d without)" % [blocked_checked, bad_blockers])
