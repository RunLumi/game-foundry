extends "res://tests/base.gd"
## Every board, those of the days too: it can be done, no two are the same figure (also turned or
## mirrored, and whatever its arrows), dots and lines keep a finger's distance on the narrowest phone, no new board has lines
## that cross without a dot, and the books get harder as their measured shares say.
const Books = preload("res://scripts/level_books.gd")
const NARROW := 303.0  # the drawing on a phone 375 wide
const DOTS_APART := 43.0
const CLEAR := 17.0


func run() -> void:
	expect(Boards.COUNT == 630 and ALL == 1001, "630 boards in the books, 371 for the days")
	var next := 0
	for book in [5, 0, 1, 2, 3, 4]:
		expect(Boards.first_of(book) == next and Boards.LISTS[book].size() == Boards.size_of(book), "book %d has its boards" % book)
		next += Boards.size_of(book)
	expect(next == Boards.COUNT, "the books hold every board once")
	var keys := {}
	var twins := 0
	for index in ALL:
		var level := Boards.make(index)
		expect(Rules.valid_path(level, level["path"]) and Rules.complete(level, level["path"]), "board %d can be done" % index)
		expect(level["path"][0] in Rules.starts(level), "board %d: the way starts where one can" % index)
		var key := _key(level)
		twins += int(keys.has(key))
		keys[key] = index
		_places(index, level)
	expect(twins == 0 and keys.size() == ALL, "no board comes twice, turned or mirrored (%d)" % twins)
	_harder()
	_days()


## The smallest text of a figure over its eight turned and mirrored positions. Arrows and double
## lines do not count: the same star with other arrows is the same star to a player.
func _key(level: Dictionary) -> String:
	var best := ""
	for m in 8:
		var put := func(p: Vector2) -> Vector2i:
			var q := p - Vector2(0.5, 0.5)
			q = Vector2(-q.x if m & 1 else q.x, -q.y if m & 2 else q.y)
			return Vector2i((Vector2(q.y, q.x) if m & 4 else q) * 40.0 + Vector2(1000.5, 1000.5))
		var lines: Array = []
		for e in level["edges"]:
			var run := Tubes.run(level["points"][e[0]], level["points"][e[1]], e[3])
			var ends: Array = [str(put.call(run[0])), str(put.call(run[-1]))]
			ends.sort()
			lines.append("%s%s%s" % [ends[0], ends[1], put.call(Tubes.part(run, 0.5)[-1])])
		lines.sort()
		var key := "".join(PackedStringArray(lines))
		if best == "" or key < best:
			best = key
	return best


func _places(index: int, level: Dictionary) -> void:
	var at: Array = level["points"].map(func(p: Vector2) -> Vector2: return p * NARROW)
	var runs: Array = level["edges"].map(func(e: Array) -> PackedVector2Array: return Tubes.run(at[e[0]], at[e[1]], e[3]))
	for a in at.size():
		for b in a:
			expect(at[a].distance_to(at[b]) >= DOTS_APART, "board %d: dots %d and %d are %d apart" % [index, a, b, at[a].distance_to(at[b])])
	if index < Boards.START:
		return  # the boards of 1.0 may cross; their lines are straight
	for i in runs.size():
		var e: Array = level["edges"][i]
		for a in at.size():
			if a in [e[0], e[1]]:
				continue
			for k in runs[i].size() - 1:
				var near: float = at[a].distance_to(Geometry2D.get_closest_point_to_segment(at[a], runs[i][k], runs[i][k + 1]))
				if near < CLEAR:
					expect(false, "board %d: dot %d is %d from line %d" % [index, a, near, i])
		for j in i:
			var f: Array = level["edges"][j]
			var share := [e[0], e[1]].filter(func(v: int) -> bool: return v in [f[0], f[1]])
			for k in runs[i].size() - 1:
				for l in runs[j].size() - 1:
					var hit: Variant = Geometry2D.segment_intersects_segment(runs[i][k], runs[i][k + 1], runs[j][l], runs[j][l + 1])
					if hit != null and not share.any(func(v: int) -> bool: return at[v].distance_to(hit) < 1.0):
						expect(false, "board %d: lines %d and %d cross without a dot" % [index, i, j])


func _harder() -> void:
	var means: Array = []
	for list in [Books.SIGNS_SHARE, Books.EASY_SHARE, Books.MEDIUM_SHARE, Books.HARD_SHARE, Books.ONE_WAY_SHARE]:
		means.append(float(list.reduce(func(sum: int, v: int) -> int: return sum + v, 0)) / list.size())
	print("  share of blind walks that finish: signs %.0f, easy %.0f, medium %.0f, hard %.0f, one way %.0f percent" % means)
	expect(means[1] > means[2] and means[2] > means[3] and means[3] > means[4], "easy, medium, hard, one way: each is harder")
	for list in [Books.EASY_SHARE, Books.MEDIUM_SHARE, Books.HARD_SHARE, Books.ONE_WAY_SHARE]:
		for i in list.size() - 1:
			expect(list[i] >= list[i + 1], "a book does not get easier")
	# The shares in the file are measured again here for some boards, with a walk of our own.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for pick in [[230, Books.EASY_SHARE], [330, Books.MEDIUM_SHARE], [430, Books.HARD_SHARE], [530, Books.ONE_WAY_SHARE]]:
		for k in [0, 50, 99]:
			var level := Boards.make(pick[0] + k)
			var starts := Rules.starts(level)
			var good := 0
			for attempt in 300:
				var at: int = starts[rng.randi_range(0, starts.size() - 1)]
				var rest := Rules.left(level, [])
				var steps := 0
				while true:
					var ways := Rules.ways(level, rest, at)
					if ways.is_empty():
						break
					var way: Array = ways[rng.randi_range(0, ways.size() - 1)]
					rest[way[0]] -= 1
					at = way[1]
					steps += 1
				good += int(steps == Rules.total(level))
			expect(absf(good / 3.0 - pick[1][k]) <= 12.0, "board %d: measured %d, written %d percent" % [pick[0] + k, good / 3, pick[1][k]])


func _days() -> void:
	expect(Boards.weekday("2027-01-01") == 4 and Boards.weekday("2026-12-28") == 0, "weekdays are right")
	var seen := {}
	for day in 371:
		var date := Time.get_date_string_from_unix_time(1798761600 + day * 86400)
		var index := Boards.day_index(date)
		expect(index >= Boards.COUNT and index < ALL and not seen.has(index), "%s has a board of its own" % date)
		seen[index] = true
		var kinds := Boards.has_twists(Boards.make(index))
		expect(kinds == (Boards.DAY_BOOKS[Boards.weekday(date)] == 4), "%s is what the page calls it" % date)
