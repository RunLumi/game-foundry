extends RefCounted
## Every board of the game by one number: 0 to 579 are the five books, from 580 on the boards of
## the days. Nothing is locked: any board can be opened at any time.

const Factory = preload("res://scripts/level_factory.gd")
const Books = preload("res://scripts/level_books.gd")
const Daily = preload("res://scripts/daily.gd")

const COUNT := 580
const PER_PAGE := 10
const NAMES := ["Small", "Easy", "Medium", "Hard", "Expert"]
const SIZES := ["5×5", "7×7", "7×9", "8×10", "9×11"]
const FIRST := [0, 180, 280, 380, 480]
const LENGTH := [180, 100, 100, 100, 100]
## The week of today's boards: [list, how many days a week it serves]
const WEEK := [[Books.DAY_EASY, 2], [Books.DAY_MEDIUM, 2], [Books.DAY_HARD, 2], [Books.DAY_EXPERT, 1]]
const DAY_COUNT := 371
const DAY_BOOKS := [1, 1, 2, 2, 3, 3, 4]  # Monday to Sunday, as an index in NAMES

static var _cache := {}


static func book_of(index: int) -> int:
	for book in range(NAMES.size() - 1, 0, -1):
		if index >= FIRST[book]:
			return book
	return 0


## The number a player sees: it starts at 1 in every book.
static func number_of(index: int) -> int:
	return index - FIRST[book_of(index)] + 1


static func book_name(book: int) -> String:
	return str(TranslationServer.translate(NAMES[book]))


static func make(index: int) -> Dictionary:
	return _board(index)["level"].duplicate(true)


## Bridges of the solution, pair by pair.
static func solution(index: int) -> Array:
	return _board(index)["bridges"].duplicate()


static func _board(index: int) -> Dictionary:
	if _cache.has(index):
		return _cache[index]
	var out := {}
	if index < FIRST[1]:
		var old: Dictionary = Factory.make(index)
		out = {"level": {"cols": 5, "rows": 5, "nodes": old["nodes"], "clues": old["clues"], "edges": old["edges"]},
			"bridges": Factory.reference_bridges(index)}
	elif index < COUNT:
		var book := book_of(index)
		out = _unpack([Books.EASY, Books.MEDIUM, Books.HARD, Books.EXPERT][book - 1][index - FIRST[book]])
	else:
		out = _unpack(_day_text(clampi(index - COUNT, 0, DAY_COUNT - 1)))
	_cache[index] = out
	return out


static func _day_text(day: int) -> String:
	for part in WEEK:
		if day < part[0].size():
			return part[0][day]
		day -= part[0].size()
	return ""


## Columns, every square (a number is an island), "|", the bridges of the solution. Pairs are
## counted island by island in reading order: first to the right, then below.
static func _unpack(text: String) -> Dictionary:
	var cols := int(text[0])
	var cut := text.find("|")
	var cells := text.substr(1, cut - 1)
	var rows := cells.length() / cols
	var nodes: Array = []
	var clues: Array = []
	var island_at := {}
	for i in cells.length():
		if cells[i] != ".":
			island_at[i] = nodes.size()
			nodes.append([i / cols, i % cols])
			clues.append(int(cells[i]))
	var edges: Array = []
	for a in nodes.size():
		var row: int = nodes[a][0]
		var column: int = nodes[a][1]
		for c in range(column + 1, cols):
			if island_at.has(row * cols + c):
				edges.append([a, island_at[row * cols + c]])
				break
		for r in range(row + 1, rows):
			if island_at.has(r * cols + column):
				edges.append([a, island_at[r * cols + column]])
				break
	var bridges: Array = []
	for i in range(cut + 1, text.length()):
		bridges.append(int(text[i]))
	return {"level": {"cols": cols, "rows": rows, "nodes": nodes, "clues": clues, "edges": edges}, "bridges": bridges}


## 0 for Monday to 6 for Sunday.
static func weekday(date_key: String) -> int:
	return posmod(Daily._day_number(date_key) + 3, 7)


## The board of a date: easy on Monday and Tuesday, then medium, hard, and expert on Sunday. The
## same date gives the same board everywhere; a board comes back after 53 weeks.
static func day_index(date_key: String) -> int:
	var week := floori((Daily._day_number(date_key) + 3) / 7.0)
	var day := weekday(date_key)
	var first := COUNT
	for part in WEEK:
		if day < part[1]:
			return first + posmod((week * int(part[1]) + day) * 37, part[0].size())
		day -= part[1]
		first += part[0].size()
	return first
