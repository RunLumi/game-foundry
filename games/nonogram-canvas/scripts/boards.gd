extends RefCounted
## All boards by one number: the shelves Small (the 130 of version 1.0, same numbers), Medium, Large and
## Murals, then the tiles of the days. A board knows its numbers, its answer and its final colors.

const Art = preload("res://scripts/picture_books.gd")
const Rules = preload("res://scripts/rules.gd")
const SMALL := 0
const MEDIUM := 1
const LARGE := 2
const MURALS := 3
const SIZES := [130, 96, 60, 72]
const COUNT := 358
const DAY_COUNT := 371
const START := 0
const PER_MURAL := 12  # panels, three in a row
const MURAL_ROW := 3
const SHELF_NAMES := ["size|Small", "size|Medium", "size|Large", "Murals"]

static var _made := {}
static var _paintings := {}


static func shelf_of(index: int) -> int:
	var left := index
	for shelf in SIZES.size():
		if left < SIZES[shelf]:
			return shelf
		left -= SIZES[shelf]
	return SIZES.size()  # a tile


static func first_of(shelf: int) -> int:
	var at := 0
	for s in shelf:
		at += SIZES[s]
	return at


static func number_of(index: int) -> int:
	return index - first_of(shelf_of(index)) + 1


static func shelf_name(shelf: int) -> String:
	return _t(SHELF_NAMES[shelf])


## The mural a board belongs to, or -1.
static func mural_of(index: int) -> int:
	return (index - first_of(MURALS)) / PER_MURAL if shelf_of(index) == MURALS else -1


static func mural_count() -> int:
	return SIZES[MURALS] / PER_MURAL


static func mural_first(mural: int) -> int:
	return first_of(MURALS) + mural * PER_MURAL


## The tile of a date. 53 weeks go round, so Saturday and Sunday always get a large one.
static func day_index(date_key: String) -> int:
	var day := int(floor(Time.get_unix_time_from_datetime_string(date_key + "T12:00:00") / 86400.0))
	return COUNT + posmod(day + 3, DAY_COUNT)  # 1970-01-01 was a Thursday; the tiles begin on a Monday


static func _source(index: int) -> String:
	var shelf := shelf_of(index)
	var at := index - first_of(shelf)
	match shelf:
		SMALL:
			return Art.SMALL[at]
		MEDIUM:
			return Art.MEDIUM[at]
		LARGE:
			return Art.LARGE[at]
		MURALS:
			return Art.MURALS[at]
	return Art.TILES[at]


## {"n": side, "rows", "cols": numbers of each line, "answer": 1 painted or 0, "ground", "paint": final colors}
static func make(index: int) -> Dictionary:
	var i := clampi(index, 0, COUNT + DAY_COUNT - 1)
	if not _made.has(i):
		_made[i] = parse(_source(i))
	return _made[i]


static func parse(text: String) -> Dictionary:
	var parts := text.split(" ")
	var lines := parts[1].split("/")
	var n := lines.size()
	var answer: Array = []
	var paint: Array = []
	for line in lines:
		for c in n:
			var ch := line[c]
			answer.append(1 if ch != "." and ch == ch.to_upper() else 0)
			paint.append(Art.GROUNDS[parts[0]] if ch == "." else Art.PAINTS[ch.to_upper()])
	var board := {"n": n, "answer": answer, "paint": paint, "ground": Art.GROUNDS[parts[0]], "rows": [], "cols": []}
	for k in n:
		board["rows"].append(Rules.runs(Rules.line(answer, k, false, n)))
		board["cols"].append(Rules.runs(Rules.line(answer, k, true, n)))
	return board


## The finished picture, one dot for each square.
static func painting(index: int) -> ImageTexture:
	if not _paintings.has(index):
		var board := make(index)
		var n: int = board["n"]
		var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for i in n * n:
			image.set_pixel(i % n, i / n, board["paint"][i])
		_paintings[index] = ImageTexture.create_from_image(image)
	return _paintings[index]


static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
