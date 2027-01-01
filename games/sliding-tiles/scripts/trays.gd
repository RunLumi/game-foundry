extends RefCounted
## The sliding tiles books: 540 boards in five books, one running index each. Book 0 is the 180
## classic 3x3 starts (classics.gd). The other books are scrambled from their index with an own
## 32-bit generator, so boards never change with an engine update. Results of `make` are cached:
## callers must not change them.

const Rules := preload("res://scripts/rules.gd")
const Classics := preload("res://scripts/classics.gd")

const NAMES: Array = ["Eight", "Fifteen", "Other orders", "Twenty-four", "Thirty-five"]
const SIDES: Array = [3, 4, 4, 5, 6]
const LENGTH: Array = [180, 160, 80, 80, 40]
const FIRST: Array = [0, 180, 340, 420, 500]
const COUNT := 540
const PER_PAGE := 10
const GOALS: Array = ["rows", "columns", "backwards", "snake", "snail"]
const DAY_SIDES: Array = [3, 4, 4, 5, 4, 5, 4]
const FRIDAY := 4
const PICTURES := 24
const GENTLE_INDEX := 180
const GENTLE_MIN := 6
const DAY_SALT := 0x5EED
const PICTURE_SALT := 0x91C7
const MASK32 := 0xFFFFFFFF
const DIRS: Array = [[0, -1], [-1, 0], [0, 1], [1, 0]]

static var _cache: Dictionary = {}


## Book of a running index, or -1 outside 0..COUNT-1.
static func book_of(index: int) -> int:
	if index < 0 or index >= COUNT:
		return -1
	var book := 0
	for b in SIDES.size():
		if index >= FIRST[b]:
			book = b
	return book


## Number inside its book, counted from 1; -1 outside 0..COUNT-1.
static func number_of(index: int) -> int:
	var book := book_of(index)
	if book < 0:
		return -1
	return index - FIRST[book] + 1


## The finished board of side n for one goal kind. The gap is always the last cell.
static func goal(n: int, kind: String) -> Array:
	var cells := n * n
	var out: Array = []
	out.resize(cells)
	match kind:
		"columns":
			for c in n:
				for r in n:
					out[r * n + c] = (c * n + r + 1) % cells
		"backwards":
			for i in cells:
				out[i] = cells - 1 - i
		"snake":
			var path := _snake_path(n)
			for k in cells:
				out[path[k]] = (k + 1) % cells
		"snail":
			var walk := _snail_path(n)
			for k in cells:
				out[walk[k]] = (cells - k) % cells
		_:
			# "rows" (and any unknown kind): 1, 2, 3 left to right, top to bottom.
			for i in cells:
				out[i] = (i + 1) % cells
	return out


## One board by running index: {"index","book","n","kind","goal","start","minimum","picture"}.
## Returns {} when the index is outside the books.
static func make(index: int) -> Dictionary:
	if book_of(index) < 0:
		return {}
	if not _cache.has(index):
		_cache[index] = _build(index)
	return _cache[index]


## Today's board for "YYYY-MM-DD", the same form as `make` with index and book -1.
## Returns {} for a string that is not a date.
static func day(date_key: String) -> Dictionary:
	var ymd := _ymd(date_key)
	if ymd.is_empty():
		return {}
	var days := _days_from_civil(ymd[0], ymd[1], ymd[2])
	var wd := posmod(days + 3, 7)
	var n: int = DAY_SIDES[wd]
	var kind := "rows"
	if wd == FRIDAY:
		kind = GOALS[1 + posmod(_week(days, wd), 4)]
	var target := goal(n, kind)
	return {
		"index": -1,
		"book": -1,
		"n": n,
		"kind": kind,
		"goal": target,
		"start": _shuffle(n, target, _seed(days + DAY_SALT)),
		"minimum": 0,
		"picture": _seed(days + PICTURE_SALT) % PICTURES,
	}


## Monday 0 to Sunday 6 for "YYYY-MM-DD"; -1 when it is not a date.
static func weekday(date_key: String) -> int:
	var ymd := _ymd(date_key)
	if ymd.is_empty():
		return -1
	return posmod(_days_from_civil(ymd[0], ymd[1], ymd[2]) + 3, 7)


static func _build(index: int) -> Dictionary:
	var book := book_of(index)
	var n: int = SIDES[book]
	var k: int = index - FIRST[book]
	var kind := "rows"
	var minimum := 0
	var start: Array
	if book == 0:
		start = Classics.STARTS[index].duplicate()
		minimum = int(Classics.DEPTHS[index])
	else:
		kind = _kind_of(book, k)
		start = _scramble(index, book, n, kind, k)
	return {
		"index": index,
		"book": book,
		"n": n,
		"kind": kind,
		"goal": goal(n, kind),
		"start": start,
		"minimum": minimum,
		"picture": index % PICTURES,
	}


static func _kind_of(book: int, k: int) -> String:
	if book == 2:
		return GOALS[1 + k % 4]
	return "rows"


## Walk of slides from the goal while the ramp allows it, otherwise a full shuffle.
static func _scramble(index: int, book: int, n: int, kind: String, k: int) -> Array:
	var state := _seed(index * 1009 + 7)
	var target := goal(n, kind)
	var steps := _steps(book, k)
	if steps == 0:
		return _shuffle(n, target, state)
	var need := GENTLE_MIN if index == GENTLE_INDEX else 1
	return _walk(n, target, steps, state, need)


## Slides from the goal for number k of a book; 0 means a full shuffle.
@warning_ignore("integer_division")
static func _steps(book: int, k: int) -> int:
	match book:
		1:
			return 10 + 4 * k if k < 40 else 0
		2:
			return 12 + 6 * (k / 4) if k < 32 else 0
		3:
			return 20 + 10 * k if k < 20 else 0
		4:
			return 40 + 20 * k if k < 10 else 0
	return 0


## A random walk of `steps` single slides from the goal that never undoes the slide just made.
## It is repeated with fresh randomness until the board is not complete and its tiles are at
## least `need` cells of Manhattan distance from home.
static func _walk(n: int, target: Array, steps: int, state: int, need: int) -> Array:
	var s := state
	for attempt in 10000:
		var e: Array = target.duplicate()
		var gap: int = target.size() - 1
		var prev := -1
		for i in steps:
			s = _xs(s)
			var options := _moves(n, gap, prev)
			var cell: int = options[s % options.size()]
			e = Rules.push(n, e, cell)
			prev = gap
			gap = cell
		if not Rules.complete(e, target) and _manhattan(n, e, target) >= need:
			return e
	push_error("sliding tiles: no walk of %d slides reached the distance %d" % [steps, need])
	return target.duplicate()


## A full Fisher-Yates shuffle, repaired to a solvable board that is not already finished.
static func _shuffle(n: int, target: Array, state: int) -> Array:
	var s := state
	for attempt in 10000:
		var e: Array = target.duplicate()
		for i in range(e.size() - 1, 0, -1):
			s = _xs(s)
			_swap(e, i, s % (i + 1))
		if not Rules.solvable(n, e, target):
			_swap(e, e.find(1), e.find(2))
		if not Rules.complete(e, target):
			return e
	return target.duplicate()


## Cells of the snake path from the top row down: rows alternate, the last row runs left to right.
static func _snake_path(n: int) -> Array:
	var path: Array = []
	for r in n:
		var cols := range(n)
		if (n - 1 - r) % 2 == 1:
			cols.reverse()
		for c in cols:
			path.append(r * n + c)
	return path


## Cells of the spiral walk from the bottom-right corner inward: left, up, right, down, and so on.
static func _snail_path(n: int) -> Array:
	var cells := n * n
	var walk: Array = [cells - 1]
	var seen := {cells - 1: true}
	var row := n - 1
	var col := n - 1
	var d := 0
	var guard := 0
	while walk.size() < cells and guard < 8 * cells:
		guard += 1
		var nr: int = row + DIRS[d][0]
		var nc: int = col + DIRS[d][1]
		if nr >= 0 and nr < n and nc >= 0 and nc < n and not seen.has(nr * n + nc):
			row = nr
			col = nc
			seen[nr * n + nc] = true
			walk.append(nr * n + nc)
		else:
			d = (d + 1) % 4
	return walk


## Cells next to the gap, except the cell the last slide came from.
static func _moves(n: int, gap: int, prev: int) -> Array:
	var out: Array = []
	var row := gap / n
	var col := gap % n
	if row > 0:
		out.append(gap - n)
	if row < n - 1:
		out.append(gap + n)
	if col > 0:
		out.append(gap - 1)
	if col < n - 1:
		out.append(gap + 1)
	out.erase(prev)
	return out


@warning_ignore("integer_division")
static func _manhattan(n: int, e: Array, target: Array) -> int:
	var total := 0
	for i in e.size():
		var v: int = e[i]
		if v == 0:
			continue
		var j := target.find(v)
		total += absi(i / n - j / n) + absi(i % n - j % n)
	return total


static func _swap(arr: Array, i: int, j: int) -> void:
	var t = arr[i]
	arr[i] = arr[j]
	arr[j] = t


## Seed from any integer: 32-bit hash, never 0.
static func _seed(a: int) -> int:
	var h := _hash32(a)
	return h if h != 0 else 1


static func _hash32(a: int) -> int:
	var x := a & MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & MASK32
	return (x >> 16) ^ x


## xorshift32 step: keeps the state inside 32 bits and never reaches 0.
static func _xs(s: int) -> int:
	var x := s ^ ((s << 13) & MASK32)
	x = x ^ (x >> 17)
	x = x ^ ((x << 5) & MASK32)
	return x


static func _ymd(date_key: String) -> Array:
	var p := date_key.split("-")
	if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int():
		return []
	var y := int(p[0])
	var m := int(p[1])
	var d := int(p[2])
	if y < 1 or m < 1 or m > 12 or d < 1 or d > 31:
		return []
	return [y, m, d]


## Days since 1970-01-01 (proleptic Gregorian calendar), integer arithmetic only.
@warning_ignore("integer_division")
static func _days_from_civil(year: int, month: int, day_of_month: int) -> int:
	var y := year - 1 if month <= 2 else year
	var era := y / 400
	var yoe := y - era * 400
	var mp := month + 9 if month <= 2 else month - 3
	var doy := (153 * mp + 2) / 5 + day_of_month - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


## Monday-based week number, constant within one week.
@warning_ignore("integer_division")
static func _week(days: int, wd: int) -> int:
	return (days - wd) / 7
