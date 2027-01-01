extends SceneTree
## The rules without a screen: every board of data/fields.json is read, its stored road is checked against the
## four rules, and the game's own reasoning must reach exactly that road (so it is the only one). Then the
## hint is followed from the empty board and from half-laid roads, and broken roads must be refused.

const Rules = preload("res://scripts/rules.gd")

var checks := 0
var failed := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		if failed < 30:
			printerr("FAIL: " + what)


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fields.json"))
	var boards: Array = data["boards"]
	ok(boards.size() == 180, "180 boards")
	ok((data["parishes"] as Array).size() == 6, "six parishes")
	var seen := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 6901
	for i in boards.size():
		var b = Rules.read(boards[i])
		ok(b != null, "board %d reads" % i)
		if b == null:
			continue
		var key := "%s|%s" % [boards[i]["f"], str(boards[i]["n"])]
		ok(not seen.has(key), "board %d is not a repeat" % i)
		seen[key] = true
		var road: Array = []
		for e in b.ne:
			road.append(b.answer[e] == Rules.ON)
		ok(b.is_done(road), "board %d: the stored road keeps the four rules" % i)
		ok(b.problems(road).is_empty(), "board %d: the stored road shows no problem" % i)
		# reasoning alone reaches the stored road
		var edge := PackedByteArray()
		edge.resize(b.ne)
		var used := PackedByteArray()
		used.resize(b.w * b.h)
		ok(b.think(edge, used, null, b.tries) == 1, "board %d: reasoning decides every stretch" % i)
		ok(edge == b.answer, "board %d: reasoning reaches the stored road" % i)
		if b.tries > 0:
			var e1 := PackedByteArray()
			e1.resize(b.ne)
			var u1 := PackedByteArray()
			u1.resize(b.w * b.h)
			ok(b.think(e1, u1, null, b.tries - 1) == 0, "board %d: needs all %d of its suppose steps" % [i, b.tries])
		# numbers: a field's number is the count of its road squares
		var deg: PackedInt32Array = b.degrees(road)
		for f in b.number.size():
			ok(b.number[f] < 0 or b.number[f] == b.count_in(f, deg), "board %d field %d: number is true" % [i, f])
			ok(b.gates_in(f, road) == 2, "board %d field %d: entered once" % [i, f])
		# the hint alone lays the whole road, one right stretch at a time, and never names a laid stretch
		var mine: Array = []
		mine.resize(b.ne)
		mine.fill(false)
		var laid := 0
		var reasons := 0
		while laid <= b.ne:
			var hnt: Dictionary = b.hint(mine)
			if hnt.is_empty():
				break
			var e: int = hnt["edge"]
			ok(not hnt["wrong"] and b.answer[e] == Rules.ON and not mine[e], "board %d: hint names a missing right stretch" % i)
			if int(hnt["why"]) > 0:
				reasons += 1
			mine[e] = true
			laid += 1
		ok(b.is_done(mine), "board %d: the hint alone finishes the road" % i)
		ok(reasons == laid, "board %d: every hint from the empty board has a reason (%d of %d)" % [i, reasons, laid])
		# a wrong stretch is named first
		var wrong := -1
		for e in b.ne:
			if b.answer[e] != Rules.ON:
				wrong = e
				break
		if wrong >= 0:
			var half: Array = road.duplicate()
			half[wrong] = true
			var hw: Dictionary = b.hint(half)
			ok(hw.get("wrong", false) and int(hw["edge"]) == wrong, "board %d: the hint names a wrong stretch first" % i)
			ok(not b.is_done(half), "board %d: a road with one stretch too many is not done" % i)
		# from a random half of the right stretches the hint still finishes
		var part: Array = []
		for e in b.ne:
			part.append(b.answer[e] == Rules.ON and rng.randf() < 0.5)
		var guard := 0
		while guard <= b.ne:
			var hp: Dictionary = b.hint(part)
			if hp.is_empty():
				break
			ok(b.answer[int(hp["edge"])] == Rules.ON, "board %d: hint from a half road is right" % i)
			part[int(hp["edge"])] = true
			guard += 1
		ok(b.is_done(part), "board %d: hint finishes a half road" % i)
		# one stretch missing is not done; between() agrees with ends
		for e in b.ne:
			ok(b.between(b.ends[e].x, b.ends[e].y) == e and b.between(b.ends[e].y, b.ends[e].x) == e, "board %d: between %d" % [i, e])
			if b.answer[e] == Rules.ON and e % 7 == 0:
				var less: Array = road.duplicate()
				less[e] = false
				ok(not b.is_done(less), "board %d: a road with a gap is not done" % i)
		ok(b.between(0, b.w * b.h - 1) == -1 and b.between(b.w - 1, b.w) == -1, "board %d: far squares have no stretch" % i)
	# broken data is refused
	ok(Rules.read({}) == null, "empty board refused")
	ok(Rules.read({"w": 4, "h": 4, "f": "abc", "n": [1], "road": ""}) == null, "short field map refused")
	ok(Rules.read({"w": 2, "h": 2, "f": "aabz", "n": [1, 1], "road": "1111"}) == null, "unknown field refused")
	ok(Rules.read({"w": 2, "h": 2, "f": "aabb", "n": [2, 2], "road": "11"}) == null, "short road refused")
	# problems: a fork, a ring too early, a field entered twice, a number passed
	var b0 = Rules.read(boards[0])
	var r0: Array = []
	r0.resize(b0.ne)
	r0.fill(false)
	ok(b0.problems(r0).is_empty() and not b0.is_done(r0), "an empty board has no problem and is not done")
	for e in b0.of[5]:
		r0[e] = true
	var kinds := {}
	for p in b0.problems(r0):
		kinds[p["kind"]] = true
	ok(kinds.has(Rules.P_FORK), "four stretches at one square is a fork")
	var ring: Array = []
	ring.resize(b0.ne)
	ring.fill(false)
	for pair in [[0, 1], [1, 5], [4, 5], [0, 4]]:
		ring[b0.between(pair[0], pair[1])] = true
	kinds.clear()
	for p in b0.problems(ring):
		kinds[p["kind"]] = true
	ok(kinds.has(Rules.P_RING) or b0.is_done(ring), "a small closed ring is a problem")
	print("test_rules: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)
