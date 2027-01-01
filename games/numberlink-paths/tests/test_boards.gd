extends "res://tests/base.gd"
## All 1,031 boards: they can be read, their answer finishes them, no two are the same (also turned or
## mirrored), and for every new one the reasons of the hints suffice, which leaves only one solution.


func run() -> void:
	expect(Boards.LISTS.map(func(l: Array) -> int: return l.size()) == Boards.SHELF.map(func(s: Array) -> int: return s[2]), "every book is full")
	expect(Boards.SHELF.reduce(func(n: int, s: Array) -> int: return n + s[2], 0) == Boards.COUNT, "%d boards in all" % Boards.COUNT)
	expect(Boards.Books.DAY_EASY.size() == 106 and Boards.Books.DAY_MEDIUM.size() == 106 and Boards.Books.DAY_HARD.size() == 106 and Boards.Books.DAY_EXPERT.size() == 53, "53 weeks of days")
	var seen := {}
	var top := 0
	for index in ALL:
		var l := Boards.make(index)
		top = maxi(top, l["stops"].size())
		expect(l["w"] <= 8 and l["h"] <= 10 and l["stops"].size() <= 10, "board %d fits the page and the colors" % index)
		expect(Rules.checked(l, Boards.answer(l)) == Boards.answer(l) and Rules.complete(l, Boards.answer(l)), "board %d: the answer is one" % index)
		for twin in l["stops"]:
			expect(index < Boards.START or not Rules.adjacent(l, twin[0], twin[1]), "board %d: no twins side by side" % index)
		var shape := _shape(l)
		expect(not seen.has(shape), "board %d is board %s again" % [index, str(seen.get(shape, ""))])
		seen[shape] = index
	print("  most lines on a board: %d" % top)
	_ramp()


## The smallest of the eight views of the stops.
func _shape(l: Dictionary) -> String:
	var w: int = l["w"]
	var h: int = l["h"]
	var best := ""
	for turn in 8:
		var pairs: Array = l["stops"].map(func(twin: Array) -> Array:
			var out := twin.map(func(c: int) -> int:
				var x := w - 1 - c % w if turn & 2 else c % w
				var y := h - 1 - c / w if turn & 4 else c / w
				return x * h + y if turn & 1 else y * w + x)
			out.sort()
			return out)
		pairs.sort()
		var text := "%d %s" % [h if turn & 1 else w, str(pairs)]
		if best == "" or text < best:
			best = text
	return best


## Easy never needs more than the next square; Medium and Hard look one square ahead, Hard far more
## often; Expert looks further. Counted with the reasons of the hints.
func _ramp() -> void:
	var average: Array = []
	for book in 4:
		var looks := 0
		var later := 0
		var boards := 0
		for index in range(Boards.first_of(book), Boards.first_of(book) + Boards.size_of(book), 3):
			var l := Boards.make(index)
			var lines := Rules.blank(l)
			boards += 1
			while not Rules.complete(l, lines):
				var why := Hints.reason(l, lines)
				expect(why["text"] != Hints.PLAIN, "board %d never runs out of reasons" % index)
				looks += int(why["text"] != Hints.ONE_WAY)
				later += int(why["text"] == Hints.LATER)
				lines = Rules.draw(l, lines, why["line"], why["arm"], lines[why["line"]][why["arm"]] + [why["to"]])
				expect(Hints.mistake(l, lines).is_empty(), "board %d: a reason never leads astray" % index)
		average.append([float(looks) / boards, float(later) / boards])
		print("  %s: squares that need a look ahead %.1f, of them far ahead %.1f" % [Boards.SHELF[book][0], average[-1][0], average[-1][1]])
	expect(average[0][0] == 0.0 and average[1][0] > 0.0 and average[2][0] > average[1][0] * 2.0, "each book asks more than the one before")
	expect(average[2][1] == 0.0 and average[3][1] >= 2.0, "and Expert looks further ahead")
