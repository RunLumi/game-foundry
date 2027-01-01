extends RefCounted
## The four books, one after the other in one row of numbers, and the boards of the day behind them.
## The first book holds the 130 boards of version 1.0 in their old order: saves point at them.

const Factory = preload("res://scripts/level_factory.gd")
const Books = preload("res://scripts/level_books.gd")
const PER_PAGE := 10
const NAMES := ["Easy", "Medium", "Hard", "Expert"]
const SIZES := ["4 × 4", "5 × 5", "6 × 6", "7 × 7"]
const FIRST := [0, 130, 230, 380]
const LENGTH := [130, 100, 150, 100]
const COUNT := 480
## Today's boards: 5x5, then 6x6, then 7x7, numbered after the books.
const DAY_FIRST := [480, 520, 580]
const DAY_LENGTH := [40, 60, 40]
const DAY_COUNT := 140
## Monday to Sunday: which size, as a book.
const DAY_BOOKS := [1, 1, 2, 2, 2, 3, 3]
const OPS := {"+": "+", "x": "×", "-": "−", "/": "÷", "=": "="}

static var _made := {}


static func _line(index: int) -> String:
	if index < FIRST[2]:
		return Books.BOOK_5[index - FIRST[1]]
	if index < FIRST[3]:
		return Books.BOOK_6[index - FIRST[2]]
	if index < COUNT:
		return Books.BOOK_7[index - FIRST[3]]
	if index < DAY_FIRST[1]:
		return Books.DAYS_5[index - DAY_FIRST[0]]
	if index < DAY_FIRST[2]:
		return Books.DAYS_6[index - DAY_FIRST[1]]
	return Books.DAYS_7[index - DAY_FIRST[2]]


static func _board(index: int) -> Dictionary:
	index = clampi(index, 0, COUNT + DAY_COUNT - 1)
	if not _made.has(index):
		if index < LENGTH[0]:
			_made[index] = {"level": Factory.make(index), "solution": Factory.reference_solution(index)}
		else:
			_made[index] = unpack(_line(index))
	return _made[index]


## The board; shared by everyone who asks, so nobody may change it.
static func make(index: int) -> Dictionary:
	return _board(index)["level"]


static func solution(index: int) -> Array:
	return _board(index)["solution"]


## "aab...|6+,3-,...|1234..." : a letter for each square, a clue for each letter, the answer.
static func unpack(text: String) -> Dictionary:
	var parts := text.split("|")
	var clues := parts[1].split(",")
	var cages: Array = []
	for clue in clues:
		cages.append({"cells": [], "op": OPS[clue.right(1)], "target": int(clue.left(-1))})
	for cell in parts[0].length():
		cages[parts[0].unicode_at(cell) - 97]["cells"].append(cell)
	var answer: Array = []
	for c in parts[2]:
		answer.append(int(c))
	return {"level": {"size": roundi(sqrt(answer.size())), "cages": cages}, "solution": answer}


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
