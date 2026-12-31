extends RefCounted
## Every board of the game by one number. 0 to 189 are the boards of version 1.0 ("First trails"),
## so its saves stay right; 190 to 629 are the new books; from 630 on the boards of the days.
## Nothing is locked: any board can be opened at any time.

const Books = preload("res://scripts/level_books.gd")
const First = preload("res://scripts/first_trails.gd")
const Daily = preload("res://scripts/daily.gd")

const COUNT := 630
const START := 190  # the first sign: a new player begins here
const PER_PAGE := 10
## In the order of the shelf: [name, first board, boards]
const SHELF := [["Signs", 190, 40], ["Easy", 230, 100], ["Medium", 330, 100], ["Hard", 430, 100],
	["One way", 530, 100], ["First trails", 0, 190]]
const LISTS := [Books.SIGNS, Books.EASY, Books.MEDIUM, Books.HARD, Books.ONE_WAY, First.FIRST]
## The week of today's boards: [list, how many days a week it serves]
const WEEK := [[Books.DAY_EASY, 2], [Books.DAY_MEDIUM, 2], [Books.DAY_ONE_WAY, 2], [Books.DAY_HARD, 1]]
const DAY_COUNT := 371
const DAY_BOOKS := [1, 1, 2, 2, 4, 4, 3]  # Monday to Sunday, as an index in SHELF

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


## {"points": [Vector2, 0 to 1], "edges": [[from, to, kind, bend]], "near": for each dot the lines one
## can leave it by as [line, dot], "path": one way to do it}
static func make(index: int) -> Dictionary:
	if _cache.has(index):
		return _cache[index]
	var parts := text_of(index).split("|")
	var points: Array = []
	for pair in parts[0].split(" "):
		var xy := pair.split(",")
		points.append(Vector2(int(xy[0]), int(xy[1])) / 1000.0)
	var edges: Array = []
	var near: Array = points.map(func(_p: Vector2) -> Array: return [])
	for word in parts[1].split(" "):
		var v := word.split(",")
		var edge := [int(v[0]), int(v[1]), int(v[2]) if v.size() > 2 else 0, int(v[3]) / 1000.0 if v.size() > 3 else 0.0]
		near[edge[0]].append([edges.size(), edge[1]])
		if edge[2] != 1:
			near[edge[1]].append([edges.size(), edge[0]])
		edges.append(edge)
	var path := Array(parts[2].split(" ")).map(func(s: String) -> int: return int(s))
	var level := {"points": points, "edges": edges, "near": near, "path": path}
	if _cache.size() > 240:
		_cache.clear()
	_cache[index] = level
	return level


static func has_twists(level: Dictionary) -> bool:
	return level["edges"].any(func(e: Array) -> bool: return e[2] != 0)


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
