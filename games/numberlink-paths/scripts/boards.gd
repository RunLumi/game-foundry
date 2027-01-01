extends RefCounted
## Every board of the game by one number. 0 to 109 are the boards of version 1.0 ("First lines"), so
## its saves stay right; 110 to 659 are the new books; from 660 on the boards of the days.
## Nothing is locked: any board can be opened at any time.

const Books = preload("res://scripts/level_books.gd")
const Daily = preload("res://scripts/daily.gd")

const COUNT := 660
const START := 110  # a new player begins here
## In the order of the shelf: [name, first board, boards]
const SHELF := [["Easy", 110, 100], ["Medium", 210, 150], ["Hard", 360, 150], ["Expert", 510, 150], ["First lines", 0, 110]]
const LISTS := [Books.EASY, Books.MEDIUM, Books.HARD, Books.EXPERT, Books.FIRST]
## The week of today's boards: [list, how many days a week it serves], Monday first
const WEEK := [[Books.DAY_EASY, 2], [Books.DAY_MEDIUM, 2], [Books.DAY_HARD, 2], [Books.DAY_EXPERT, 1]]
const DAY_COUNT := 371
const DAY_BOOKS := [0, 0, 1, 1, 2, 2, 3]  # Monday to Sunday, as an index in SHELF

static var _cache := {}


static func book_of(index: int) -> int:
	for book in SHELF.size():
		if index >= SHELF[book][1] and index < SHELF[book][1] + SHELF[book][2]:
			return book
	return 0


static func first_of(book: int) -> int:
	return SHELF[book][1]


static func size_of(book: int) -> int:
	return SHELF[book][2]


## The number a player sees: from 1 inside a book.
static func number_of(index: int) -> int:
	return index - first_of(book_of(index)) + 1


static func book_name(book: int) -> String:
	return str(TranslationServer.translate(SHELF[book][0]))


static func text_of(index: int) -> String:
	if index >= COUNT:
		return _day_text(index - COUNT)
	var book := book_of(index)
	return LISTS[book][index - first_of(book)]


## {"w", "h", "stops": [[a, b]], "stop_at": square -> line, "near": for each square its neighbours,
##  "answer": for each line its squares from a to b, "single": no other way finishes the board}. About
## half of the boards of 1.0 have a second one, because their lines may now run beside themselves.
static func make(index: int) -> Dictionary:
	if not _cache.has(index):
		if _cache.size() > 240:
			_cache.clear()
		_cache[index] = parse(text_of(index)).merged({"single": index >= START})
	return _cache[index]


static func parse(text: String) -> Dictionary:
	var halves := text.split(" ")
	var w := int(halves[0].get_slice("x", 0))
	var h := int(halves[0].get_slice("x", 1))
	var steps := [-w, 1, w, -1]
	var stops: Array = []
	var stop_at := {}
	var answer: Array = []
	for part in halves[1].split(";"):
		var cells := [int(part.get_slice(":", 0))]
		for d in part.get_slice(":", 1):
			cells.append(cells[-1] + steps[int(d)])
		stop_at[cells[0]] = stops.size()
		stop_at[cells[-1]] = stops.size()
		stops.append([cells[0], cells[-1]])
		answer.append(cells)
	var near: Array = []
	for c in w * h:
		var ways: Array = []
		for way in [[c >= w, c - w], [c % w < w - 1, c + 1], [c < w * (h - 1), c + w], [c % w > 0, c - 1]]:
			if way[0]:
				ways.append(way[1])
		near.append(ways)
	return {"w": w, "h": h, "stops": stops, "stop_at": stop_at, "near": near, "answer": answer}


## The finished board.
static func answer(level: Dictionary) -> Array:
	return level["answer"].map(func(cells: Array) -> Array: return [cells.duplicate(), []])


# ── the days ────────────────────────────────────────────────────────────────
## 0 is Monday.
static func weekday(date_key: String) -> int:
	return posmod(Daily._day_number(date_key) + 3, 7)  # 1 January 1970 was a Thursday


## The board of a date: 53 weeks go by before one comes again.
static func day_index(date_key: String) -> int:
	return COUNT + posmod(Daily._day_number(date_key) + 3, DAY_COUNT)


static func _day_text(day: int) -> String:
	var week := day / 7
	var left := day % 7
	for part in WEEK:
		if left < part[1]:
			return part[0][week * part[1] + left]
		left -= part[1]
	return WEEK[0][0][0]
