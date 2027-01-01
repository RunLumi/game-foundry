extends SceneTree
## Checks the sliding tiles books (scripts/trays.gd) and the classic starts (scripts/classics.gd).

const Rules := preload("res://scripts/rules.gd")
const Trays := preload("res://scripts/trays.gd")
const Classics := preload("res://scripts/classics.gd")

const SNAKE4 := [4, 3, 2, 1, 5, 6, 7, 8, 12, 11, 10, 9, 13, 14, 15, 0]
const SNAIL4 := [10, 9, 8, 7, 11, 2, 1, 6, 12, 3, 4, 5, 13, 14, 15, 0]
const SNAIL3 := [5, 4, 3, 6, 1, 2, 7, 8, 0]
const GENTLE := 180
const DAYS := 800
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const DIRS := [[0, -1], [-1, 0], [0, 1], [1, 0]]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_classics()
	_check_books()
	_check_boards()
	_check_goals()
	_check_gentle()
	print("test_trays.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_classics() -> void:
	expect(Classics.STARTS.size() == 180, "classics: 180 starts")
	expect(Classics.DEPTHS.size() == 180, "classics: 180 depths")
	var goal3 := Trays.goal(3, "rows")
	for i in Classics.STARTS.size():
		var start: Array = Classics.STARTS[i]
		var depth: int = Classics.DEPTHS[i]
		expect(Rules.valid(3, start), "classic %d is a valid 3x3 board" % i)
		expect(Rules.solvable(3, start, goal3), "classic %d is solvable" % i)
		expect(depth >= 6 and depth <= 26, "classic %d depth %d in 6..26" % [i, depth])


func _check_books() -> void:
	var total := 0
	for b in Trays.SIDES.size():
		total += Trays.LENGTH[b]
		expect(Trays.FIRST[b] == total - Trays.LENGTH[b], "book %d starts at its first index" % b)
		expect(Trays.book_of(Trays.FIRST[b]) == b, "book_of first index of book %d" % b)
		expect(Trays.number_of(Trays.FIRST[b]) == 1, "number_of first board of book %d is 1" % b)
		var last: int = Trays.FIRST[b] + Trays.LENGTH[b] - 1
		expect(Trays.book_of(last) == b, "book_of last index of book %d" % b)
		expect(Trays.number_of(last) == Trays.LENGTH[b], "number_of last board of book %d" % b)
		if b > 0:
			expect(Trays.book_of(Trays.FIRST[b] - 1) == b - 1, "book_of border before book %d" % b)
	expect(total == Trays.COUNT and Trays.COUNT == 540, "books add up to 540")
	expect(Trays.NAMES.size() == 5 and Trays.GOALS.size() == 5, "five book names and goal kinds")
	expect(Trays.book_of(-1) == -1 and Trays.book_of(540) == -1, "book_of outside the range is -1")
	expect(Trays.number_of(-1) == -1 and Trays.number_of(540) == -1, "number_of outside the range is -1")
	expect(Trays.book_of(0) == 0 and Trays.book_of(539) == 4, "book_of the two ends of all books")
	expect(Trays.number_of(0) == 1 and Trays.number_of(539) == 40, "number_of the two ends of all books")


func _check_boards() -> void:
	var seen := {}
	for i in Trays.COUNT:
		var board: Dictionary = Trays.make(i)
		expect(board.get("index") == i, "board %d keeps its index" % i)
		expect(board.get("book") == Trays.book_of(i), "board %d has its book" % i)
		var n: int = board.get("n")
		var kind: String = board.get("kind")
		var start: Array = board.get("start")
		var target: Array = board.get("goal")
		expect(n == Trays.SIDES[board.get("book")], "board %d has its side" % i)
		expect(Trays.GOALS.has(kind) or kind == "rows", "board %d has a known goal" % i)
		expect(Rules.valid(n, start), "board %d start is valid" % i)
		expect(Rules.valid(n, target), "board %d goal is valid" % i)
		expect(target == Trays.goal(n, kind), "board %d goal matches its kind" % i)
		expect(target[target.size() - 1] == 0, "board %d has the gap last in its goal" % i)
		expect(Rules.solvable(n, start, target), "board %d is solvable" % i)
		expect(not Rules.complete(start, target), "board %d starts unsolved" % i)
		expect(board.get("picture") == i % 24, "board %d picture is index modulo 24" % i)
		expect(Trays.make(i) == board, "board %d is the same when asked again" % i)
		var key := str(board.get("book")) + ":" + str(start)
		expect(not seen.has(key), "board %d starts alike another board in its book" % i)
		seen[key] = true
		if board.get("book") == 0:
			expect(board.get("minimum") == Classics.DEPTHS[i], "classic %d minimum is its depth" % i)
		else:
			expect(board.get("minimum") == 0, "board %d has no verified minimum" % i)


func _check_goals() -> void:
	expect(Trays.goal(4, "snake") == SNAKE4, "4x4 snake goal is written out correctly")
	expect(Trays.goal(4, "snail") == SNAIL4, "4x4 snail goal is written out correctly")
	expect(Trays.goal(3, "snail") == SNAIL3, "3x3 snail goal is written out correctly")
	for n in [3, 4, 5, 6]:
		for kind in ["snake", "snail"]:
			var g: Array = Trays.goal(n, kind)
			expect(Rules.valid(n, g) and g[g.size() - 1] == 0, "%s goal %dx%d is valid with the gap last" % [kind, n, n])
			var where := {}
			for cell in g.size():
				where[g[cell]] = cell
			for k in range(1, n * n - 1):
				var d: int = absi(where[k] / n - where[k + 1] / n) + absi(where[k] % n - where[k + 1] % n)
				expect(d == 1, "%s %dx%d: %d and %d are neighbors" % [kind, n, n, k, k + 1])


func _check_gentle() -> void:
	var board: Dictionary = Trays.make(GENTLE)
	expect(board.get("book") == 1 and board.get("n") == 4, "board 180 is the first 4x4 board")
	var start: Array = board.get("start")
	var target: Array = board.get("goal")
	var shortest := -1
	for bound in range(0, 11):
		if _reach(4, start, target, bound, -1):
			shortest = bound
			break
	expect(shortest >= 6 and shortest <= 10, "board 180 is 6 to 10 slides from the goal (found %d)" % shortest)


func _reach(n: int, entries: Array, target: Array, left: int, prev: int) -> bool:
	if entries == target:
		return true
	if left == 0 or _far(n, entries, target) > left:
		return false
	var gap: int = entries.find(0)
	var row := gap / n
	var col := gap % n
	var cells: Array = []
	if row > 0:
		cells.append(gap - n)
	if row < n - 1:
		cells.append(gap + n)
	if col > 0:
		cells.append(gap - 1)
	if col < n - 1:
		cells.append(gap + 1)
	for cell in cells:
		if cell == prev:
			continue
		var next: Array = Rules.push(n, entries, cell)
		if not next.is_empty() and _reach(n, next, target, left - 1, gap):
			return true
	return false


func _far(n: int, entries: Array, target: Array) -> int:
	var total := 0
	for i in entries.size():
		var v: int = entries[i]
		if v == 0:
			continue
		var j: int = target.find(v)
		total += absi(i / n - j / n) + absi(i % n - j % n)
	return total
