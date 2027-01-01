extends RefCounted
## The four books, one after the other in one row of numbers, and the boards of the day behind them.

const Books = preload("res://scripts/level_books.gd")
const PER_PAGE := 10
const NAMES := ["Easy", "Medium", "Hard", "Expert"]
const SIZES := ["4 × 4", "5 × 5", "6 × 6", "7 × 7"]
const FIRST := [0, 60, 200, 350]
const LENGTH := [60, 140, 150, 100]
const COUNT := 450
## Today's boards: 5x5, then 6x6, then 7x7, numbered after the books.
const DAY_FIRST := [450, 490, 550]
const DAY_LENGTH := [40, 60, 40]
const DAY_COUNT := 140
## Monday to Sunday: which size, as a book.
const DAY_BOOKS := [1, 1, 2, 2, 2, 3, 3]

static var _made := {}


static func _line(index: int) -> String:
	var shelves: Array = [Books.BOOK_4, Books.BOOK_5, Books.BOOK_6, Books.BOOK_7, Books.DAYS_5, Books.DAYS_6, Books.DAYS_7]
	var at := clampi(index, 0, COUNT + DAY_COUNT - 1)
	for shelf in shelves:
		if at < shelf.size():
			return shelf[at]
		at -= shelf.size()
	return ""


static func _board(index: int) -> Dictionary:
	if not _made.has(index):
		_made[index] = unpack(_line(index))
	return _made[index]


## The board; shared by everyone who asks, so nobody may change it.
static func make(index: int) -> Dictionary:
	return _board(index)["level"]


static func solution(index: int) -> Array:
	return _board(index)["solution"]


## "answer|dots|tied beads|beads at the start"; the order of the dots is told in dev/make_boards.py.
static func unpack(text: String) -> Dictionary:
	var parts := text.split("|")
	var answer := _numbers(parts[0])
	var n := roundi(sqrt(answer.size()))
	var edges: Array = []
	var around := {}
	for cell in n * n:
		around[cell] = []
	for r in n:
		for c in n - 1:
			edges.append([r * n + c, r * n + c + 1, parts[1][edges.size()]])
	for cell in n * (n - 1):
		edges.append([cell, cell + n, parts[1][edges.size()]])
	for edge in edges:
		around[edge[0]].append([edge[1], edge[2]])
		around[edge[1]].append([edge[0], edge[2]])
	var tied := {}
	for cell in n * n:
		if parts[2][cell] == "1":
			tied[cell] = answer[cell]
	return {"level": {"size": n, "edges": edges, "around": around, "tied": tied, "start": _numbers(parts[3])}, "solution": answer}


static func _numbers(text: String) -> Array:
	var out: Array = []
	for c in text:
		out.append(int(c))
	return out


static func book_of(index: int) -> int:
	for book in range(3, 0, -1):
		if index >= FIRST[book]:
			return book
	return 0


static func number_of(index: int) -> int:
	return index - FIRST[book_of(index)] + 1


static func book_name(book: int) -> String:
	return str(TranslationServer.translate(NAMES[book]))


## Monday is 0.
static func weekday(date_key: String) -> int:
	var d := Time.get_datetime_dict_from_datetime_string(date_key + "T12:00:00", true)
	return posmod(int(d["weekday"]) - 1, 7)


## The board of a date, the same for everybody: weeks go through each size without a repeat.
static func day_index(date_key: String) -> int:
	var day := int(floor(Time.get_unix_time_from_datetime_string(date_key + "T12:00:00") / 86400.0))
	var week := int(floor((day + 3) / 7.0))
	var at := weekday(date_key)
	var kind: int = DAY_BOOKS[at] - 1
	var per_week := DAY_BOOKS.count(DAY_BOOKS[at])
	return DAY_FIRST[kind] + posmod(week * per_week + at - DAY_BOOKS.find(DAY_BOOKS[at]), DAY_LENGTH[kind])
