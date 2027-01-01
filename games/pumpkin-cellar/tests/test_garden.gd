extends SceneTree
## The rules (scripts/garden.gd) against a second, plain version written here with dictionaries; every garden of
## data/gardens.json can be read, is sound and is finished by the solver in exactly the pushes written beside it.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Solver = preload("res://scripts/solver.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	sets()
	walking()
	pushing()
	wedged()
	saved_positions()
	gardens()
	against_the_plain_rules()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _b(x: int, y: int) -> int:
	return Garden.bit_of(Vector2i(x, y))


func sets() -> void:
	expect(Garden.go(_b(6, 3), Garden.RIGHT) == 0 and Garden.go(_b(0, 3), Garden.LEFT) == 0, "nothing goes round the edge")
	expect(Garden.go(_b(3, 8), Garden.DOWN) == 0 and Garden.go(_b(6, 8), Garden.DOWN) == 0 and Garden.go(_b(3, 0), Garden.UP) == 0, "nor over the top or bottom")
	for d in 4:
		expect(Garden.at(Garden.go(_b(3, 4), d)) == Vector2i(3, 4) + Garden.STEP[d], "one step %d" % d)
		expect(Garden.go(Garden.go(_b(3, 4), d), Garden.back(d)) == _b(3, 4), "and back")
	expect(Garden.count(Garden.flood(1, Garden.ALL)) == 63 and Garden.count(Garden.ALL) == 63, "63 squares")
	expect(Garden.each(_b(6, 8) | _b(0, 0)) == [_b(0, 0), _b(6, 8)], "the last square is an ordinary one")
	expect(Garden.bit_of(Vector2i(7, 0)) == 0 and Garden.bit_of(Vector2i(0, 9)) == 0 and Garden.bit_of(Vector2i(-1, 0)) == 0, "outside is nothing")


func walking() -> void:
	var g := Garden.read(["b.#..", "..#..", "....."])
	var way := Garden.walk(g["floor"], _b(0, 0), _b(4, 0))
	expect(way.size() == 8, "the shortest way round the wall (%d)" % way.size())
	var at := _b(0, 0)
	for d in way:
		at = Garden.go(at, d)
		expect(at & g["floor"] != 0, "always on the floor")
	expect(at == _b(4, 0), "and it arrives")
	expect(Garden.walk(g["floor"], _b(0, 0), _b(0, 0)).is_empty() and Garden.walk(g["floor"] & ~(_b(0, 2) | _b(1, 2) | _b(2, 2)), _b(0, 0), _b(4, 0)).is_empty(), "no way, no steps")


func pushing() -> void:
	var g := Garden.read(["ob.p.", "....."])
	var t := Garden.trips(g, g["start"], g["man"], _b(3, 0))
	expect(t.has(_b(0, 0)) and t[_b(0, 0)].size() == 3, "round it and back to the hole: 3 pushes")
	expect(not t.has(_b(3, 1)), "not down: there is no square above")
	expect(not t.has(_b(3, 0)), "where it stands is not a place to go")
	var r := Garden.perform(g, g["start"], g["man"], t[_b(0, 0)])
	expect(r["boxes"] == g["goals"] and r["man"] == _b(1, 0) and Garden.is_done(g, r["boxes"]), "done, the badger beside it")
	expect(r["steps"].filter(func(s: Array) -> bool: return s[1]).size() == 3, "three of the steps are pushes")
	for bad in [[[_b(3, 0), Garden.DOWN]], [[_b(2, 0), Garden.LEFT]], [[_b(3, 0), Garden.UP]]]:
		expect(Garden.perform(g, g["start"], g["man"], bad)["steps"].is_empty(), "a push against the rules does nothing")
	var two := Garden.read(["bppo.o"])
	expect(Garden.trips(two, two["start"], two["man"], _b(1, 0)).is_empty(), "never two at a time")


func wedged() -> void:
	var g := Garden.read(["....", "bpp.", ".oo.", "...."])
	expect(Garden.stuck(g, g["start"]) == 0, "in the middle nothing is stuck")
	expect(Garden.stuck(g, _b(0, 0) | _b(1, 2)) == _b(0, 0), "in a corner it is")
	expect(Garden.stuck(g, _b(1, 0) | _b(2, 0)) != 0, "at a wall without a hole too")
	expect(Garden.stuck(g, _b(1, 2) | _b(2, 2)) == 0, "in the holes nobody is stuck")
	var block := Garden.read([".......", ".pppp..", ".......", ".oooo..", "b......"])
	expect(Garden.stuck(block, _b(2, 1) | _b(3, 1) | _b(2, 2) | _b(3, 2)) != 0, "four in a block hold each other")


func saved_positions() -> void:
	var g := Gardens.open(70)
	var v := Garden.pack(g["start"], g["man"])
	expect(Garden.unpack(g, v) == [g["start"], g["man"]], "a position comes back")
	expect(Garden.unpack(g, JSON.parse_string(JSON.stringify(v))) == [g["start"], g["man"]], "also through a file")
	var wall := 0
	while (1 << wall) & g["floor"]:
		wall += 1
	for bad in [null, [], "x", v.slice(1), v + [3], [wall] + v.slice(1), v.slice(0, -1) + [wall], [v[1]] + v.slice(1), [v[0]] + [v[1], v[1], v[1]].slice(0, v.size() - 1), [-1] + v.slice(1), [63] + v.slice(1), [0.5] + v.slice(1), [NAN] + v.slice(1), ["1"] + v.slice(1)]:
		expect(Garden.unpack(g, bad).is_empty(), "no position: %s" % str(bad))


func gardens() -> void:
	expect(Gardens.count() == 180 and Gardens.PARTS.size() * Gardens.EACH == 180, "180 gardens")
	var most := 0
	var slowest := 0
	for i in Gardens.count():
		var g := Gardens.open(i)
		expect(g["w"] <= Garden.W and g["h"] <= Garden.H, "%d fits" % i)
		expect(Garden.count(g["goals"]) == Garden.count(g["start"]) and Garden.count(g["man"]) == 1, "%d: a hole for every pumpkin, one badger" % i)
		expect(Garden.flood(g["man"], g["floor"]) == g["floor"], "%d is one garden" % i)
		expect(not g["start"] & g["goals"] and not Garden.stuck(g, g["start"]), "%d: nothing is done and nothing is stuck" % i)
		var t := Time.get_ticks_msec()
		var s := Solver.solve(g, g["start"], g["man"])
		slowest = maxi(slowest, Time.get_ticks_msec() - t)
		most = maxi(most, s["seen"])
		expect(s["found"] and s["way"].size() == g["pushes"], "%d: %d pushes, %d written" % [i, s["way"].size(), g["pushes"]])
		var end := Garden.perform(g, g["start"], g["man"], s["way"])
		expect(Garden.is_done(g, end["boxes"]), "%d: and they lead to the end" % i)
	print("most positions %d, slowest search %d ms" % [most, slowest])


# ── the same rules once more, with squares in dictionaries ──────────────────
func _plain_push(rows: Array, where: Dictionary, man: Vector2i, step: Vector2i) -> bool:
	var to := man + step
	var on := to + step
	var free := func(p: Vector2i) -> bool: return p.y >= 0 and p.y < rows.size() and p.x >= 0 and p.x < String(rows[p.y]).length() and rows[p.y][p.x] != "#"
	return free.call(to) and (not where.has(to) or (free.call(on) and not where.has(on)))


func against_the_plain_rules() -> void:
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string(Gardens.PATH))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(0, 180, 3):
		var rows: Array = data[i]["rows"]
		var g := Gardens.open(i)
		var boxes: int = g["start"]
		var man: int = g["man"]
		for _k in 60:
			var where := {}
			for b in Garden.each(boxes):
				where[Garden.at(b)] = true
			var d := rng.randi_range(0, 3)
			var here := Garden.at(man)
			var can := _plain_push(rows, where, here, Garden.STEP[d])
			var to := Garden.go(man, d)
			if where.has(here + Garden.STEP[d]):
				var r := Garden.perform(g, boxes, man, [[to, d]])
				expect(r["steps"].is_empty() != can, "%d: a push %d is allowed by both or by neither" % [i, d])
				boxes = r["boxes"]
				man = r["man"]
			else:
				expect((to & g["floor"] != 0) == can, "%d: a step" % i)
				man = to if can else man
