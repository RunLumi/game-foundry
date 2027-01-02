extends RefCounted
## The numbered trays and the tray of the day.
##
## A hundred trays on ten shores of ten. Each shore has one size and one number of kinds, so
## the step to the next shore is the only jump. A tray is built from its number (or its date),
## so it is the same for everyone who plays the same version of the game.

const COUNT := 100
const PER_SHORE := 10
## [columns, rows, kinds] of each shore. Seven columns keep a piece 44 points wide on the
## smallest phone the game is laid out for.
const SHORES: Array = [
	[5, 7, 3], [6, 7, 3], [6, 8, 3], [6, 8, 4], [7, 8, 4],
	[7, 9, 4], [7, 9, 4], [7, 9, 4], [7, 9, 5], [7, 9, 5],
]
const DAY_SPEC: Array = [7, 9, 4]
const Builder = preload("res://scripts/builder.gd")


static func shore_of(number: int) -> int:
	return clampi((number - 1) / PER_SHORE, 0, SHORES.size() - 1)


static func spec(number: int) -> Array:
	return SHORES[shore_of(number)]


static func build(number: int) -> Dictionary:
	var s := spec(number)
	return Builder.build(s[0], s[1], s[2], 40000 + number * 17)


## "2027-01-02" from Godot's date dictionary.
static func day_text(date: Dictionary) -> String:
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]


static func build_day(day: String) -> Dictionary:
	var parts := day.split("-")
	if parts.size() != 3:
		return {}
	var seed_value := int(parts[0]) * 10000 + int(parts[1]) * 100 + int(parts[2])
	return Builder.build(DAY_SPEC[0], DAY_SPEC[1], DAY_SPEC[2], seed_value)
