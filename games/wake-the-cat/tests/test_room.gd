extends SceneTree
## The rules (scripts/room.gd) and all 180 rooms (data/rooms.json): how light turns, passes and stops; every room is
## well formed, is done by its answer, by no smaller part of it and, for up to three mirrors, by nothing else (the
## generator searched the bigger ones; a sample is searched again here); no room comes twice, also not turned round;
## the hint leads from any mess to the answer. Prints checks=N failures=M.

const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	light()
	well_formed()
	answers()
	no_twins()
	advice()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _room(rows: Array, sun: Array, n: int = 1) -> Dictionary:
	return {"w": rows[0].length(), "h": rows.size(), "n": n, "rows": rows, "sun": sun, "answer": []}


func light() -> void:
	expect([0, 1, 2, 3].map(func(d: int) -> int: return Room.turned(d, Room.SLASH)) == [3, 2, 1, 0], "/ sends right up, down left, left down, up right")
	expect([0, 1, 2, 3].map(func(d: int) -> int: return Room.turned(d, Room.BACK)) == [1, 0, 3, 2], "\\ sends right down, down right, left up, up left")
	for d in 4:
		for kind in [1, 2]:
			expect(Room.turned((Room.turned(d, kind) + 2) % 4, kind) == (d + 2) % 4, "light can go back the way it came")
	var r := _room([".....", "..F..", ".....", "C.#..", "....."], [[2, 0, 1]])
	var lit: Dictionary = Room.shine(r, {})["lit"]
	expect(lit.has(Vector2i(2, 1)) and lit.has(Vector2i(2, 2)) and lit.has(Vector2i(2, 3)) and not lit.has(Vector2i(2, 4)), "flowers let it pass, furniture stops it")
	expect(not Room.is_done(r, {}), "the cat is still in the dark")
	r = _room([".C.", "...", "..."], [[0, 1, 0]])
	expect(Room.is_done(r, {Vector2i(1, 1): 1}) and not Room.is_done(r, {Vector2i(1, 1): 2}), "one mirror, the right way round")
	expect(not Room.is_done(r, {Vector2i(1, 1): 1, Vector2i(0, 2): 1}), "not with more mirrors than there are")
	r = _room([".C.", "Fs.", "..F"], [[2, 1, 2]])
	lit = Room.shine(r, {})["lit"]
	expect(lit.has(Vector2i(0, 1)) and lit.has(Vector2i(1, 2)) and not lit.has(Vector2i(1, 0)), "glass: through, and turned as by /")
	r = _room([".B.", "...", "C.."], [[1, 2, 3]])
	expect(Room.baby_lit(r, Room.shine(r, {})["lit"]), "the light goes straight to the baby")
	r = _room(["\\./", "...", "\\s/"], [[1, 0, 1]])
	expect(Room.shine(r, {})["legs"].size() < 40, "light that goes round in a circle ends")


func well_formed() -> void:
	expect(Rooms.count() == 180, "180 rooms (%d)" % Rooms.count())
	for i in Rooms.count():
		var r: Dictionary = Rooms.all()[i]
		var letters := "".join(r["rows"])
		expect(r["w"] is int and r["w"] >= 5 and r["w"] <= 7 and r["h"] >= 6 and r["h"] <= Room.MOST and r["rows"].size() == r["h"], "room %d has its size" % i)
		expect(r["rows"].all(func(row: String) -> bool: return row.length() == r["w"]), "room %d has full rows" % i)
		for k in letters.length():
			expect(letters[k] in ".#CFB/\\sz", "room %d knows its letters" % i)
		expect(letters.contains("C") and r["n"] >= 1 and r["n"] <= 5 and r["answer"].size() == r["n"], "room %d has a cat and up to five mirrors" % i)
		var part := Rooms.part_of(i)
		var new: String = ["C", "F", "/\\", "B", "sz", ""][part]
		expect(new == "" or Array(new.split("")).any(func(c: String) -> bool: return letters.contains(c)), "room %d has what is new in its part" % i)
		expect(r["sun"].size() == (2 if part == 5 else 1), "room %d has its windows" % i)
		for s in r["sun"]:
			var out: Vector2i = Vector2i(s[0], s[1]) - Room.STEP[s[2]]
			expect(Room.letter(r, out) == "" and Room.letter(r, Vector2i(s[0], s[1])) != "", "room %d: the light comes in at a wall" % i)
		expect(Rooms.number(i) == 1 or r["n"] >= Rooms.all()[i - 1]["n"] - 1, "room %d is not suddenly much smaller" % i)
	for p in 6:
		expect(Rooms.all()[p * 30]["n"] <= 2, "part %d begins gently" % p)


func answers() -> void:
	var searched := 0
	for i in Rooms.count():
		var r: Dictionary = Rooms.all()[i]
		var right := Room.answer(r)
		expect(Room.is_done(r, right), "room %d is done by its answer" % i)
		expect(right.keys().all(func(at: Vector2i) -> bool: return Room.is_floor(r, at)), "room %d: mirrors stand on the floor" % i)
		expect(not Room.is_done(r, {}), "room %d is not done at the start" % i)
		expect(not Room.baby_lit(r, Room.shine(r, {})["lit"]), "room %d does not begin with a crying baby" % i)
		for kind in [["B"], ["/", "\\"], ["s", "z"]]:
			if r["n"] <= 3 and not Room.squares(r, kind).is_empty():
				var bare := r.duplicate(true)
				for letter in kind:
					bare["rows"] = bare["rows"].map(func(row: String) -> String: return row.replace(letter, "."))
				var without := Room.solve(bare, 2)
				expect(without.size() != 1 or without[0] != right, "room %d: %s matters" % [i, str(kind)])
		for at in right:
			var less := right.duplicate()
			less.erase(at)
			expect(not Room.is_done(r, less), "room %d needs the mirror at %s" % [i, str(at)])
			less[at] = 3 - int(right[at])
			expect(not Room.is_done(r, less), "room %d needs it that way round" % i)
		if r["n"] <= 3 or i % 45 == 20:
			searched += 1
			var all := Room.solve(r, 3)
			expect(all.size() == 1 and all[0] == right, "room %d has one answer (%d)" % [i, all.size()])
	print("rooms searched again: %d" % searched)
	expect(searched > 100, "most rooms are searched again")


## A room and its turned and mirrored copies share one name.
func _name(r: Dictionary) -> String:
	var cells := []
	for y in r["h"]:
		for x in r["w"]:
			cells.append([Vector2i(x, y), Room.letter(r, Vector2i(x, y))])
	for s in r["sun"]:
		cells.append([Vector2i(s[0], s[1]) - Room.STEP[s[2]], "o"])
	var best := ""
	for t in 8:
		var out: Array = []
		for c in cells:
			var p: Vector2i = c[0]
			var ch: String = c[1]
			var flips := 0
			if t & 2:
				p.x = r["w"] - 1 - p.x
				flips += 1
			if t & 4:
				p.y = r["h"] - 1 - p.y
				flips += 1
			if t & 1:
				p = Vector2i(p.y, p.x)
			if flips == 1:
				ch = {"/": "\\", "\\": "/", "s": "z", "z": "s"}.get(ch, ch)
			if ch != ".":
				out.append("%d,%d%s" % [p.x, p.y, ch])
		out.sort()
		var text := " ".join(out)
		if best == "" or text < best:
			best = text
	return best


func no_twins() -> void:
	var seen := {}
	for i in Rooms.count():
		var n := _name(Rooms.all()[i])
		expect(not seen.has(n), "room %d is room %s again" % [i, str(seen.get(n))])
		seen[n] = i


func advice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in Rooms.count():
		var r: Dictionary = Rooms.all()[i]
		var free := Room.squares(r, ["."])
		var now := {}
		for _k in rng.randi_range(0, r["n"]):
			now[free[rng.randi_range(0, free.size() - 1)]] = rng.randi_range(1, 2)
		var steps := 0
		while not Room.is_done(r, now) and steps < 20:
			var a := Room.advice(r, now)
			steps += 1
			if a["do"] == "take":
				now.erase(a["at"])
			else:
				now[a["at"]] = a["kind"]
			expect(now.size() <= r["n"], "room %d: the hint never asks for more mirrors than there are" % i)
		expect(Room.is_done(r, now) and Room.advice(r, now).is_empty(), "room %d: the hint leads to the answer in %d steps" % [i, steps])
