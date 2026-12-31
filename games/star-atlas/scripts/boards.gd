extends RefCounted
## Every board of the game by one number: 0 to 499 are the five books, from 500 on the boards of
## the days. Nothing is locked: any board can be opened at any time.

const Factory = preload("res://scripts/level_factory.gd")
const Books = preload("res://scripts/level_books.gd")
const Daily = preload("res://scripts/daily.gd")

const COUNT := 500
const PER_BOOK := 100
const PER_PAGE := 10
const NAMES := ["Mixed", "Easy", "Medium", "Hard", "Expert"]
const SIZES := ["5×5 – 8×8", "6×6 – 7×7", "7×7 – 8×8", "8×8", "9×9"]
## The week of today's boards: [list, how many days a week it serves]
const WEEK := [[Books.DAY_EASY, 2], [Books.DAY_MEDIUM, 2], [Books.DAY_HARD, 2], [Books.DAY_EXPERT, 1]]
const DAY_COUNT := 371
const DAY_BOOKS := [1, 1, 2, 2, 3, 3, 4]  # Monday to Sunday, as an index in NAMES

static var _cache := {}


static func book_of(index: int) -> int:
	return clampi(index / PER_BOOK, 0, NAMES.size() - 1)


## The number a player sees: 1 to 100 inside a book.
static func number_of(index: int) -> int:
	return index % PER_BOOK + 1


static func book_name(book: int) -> String:
	return str(TranslationServer.translate(NAMES[book]))


static func make(index: int) -> Dictionary:
	return {"size": _board(index)["size"], "regions": _board(index)["regions"].duplicate()}


static func queens(index: int) -> Array:
	return _board(index)["queens"].duplicate()


static func _board(index: int) -> Dictionary:
	if _cache.has(index):
		return _cache[index]
	var out := {}
	if index < PER_BOOK:
		var old := Factory.make(index)
		out = {"size": old["size"], "regions": old["regions"], "queens": Factory.reference_stars(index)}
	elif index < COUNT:
		var book: Array = [Books.EASY, Books.MEDIUM, Books.HARD, Books.EXPERT][index / PER_BOOK - 1]
		out = _unpack(book[index % PER_BOOK])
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


## "region of every square" + "column of the queen in every row"
static func _unpack(text: String) -> Dictionary:
	var n := 5
	while n * n + n < text.length():
		n += 1
	var regions: Array = []
	for i in n * n:
		regions.append(int(text[i]))
	var places: Array = []
	for r in n:
		places.append(r * n + int(text[n * n + r]))
	return {"size": n, "regions": regions, "queens": places}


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
