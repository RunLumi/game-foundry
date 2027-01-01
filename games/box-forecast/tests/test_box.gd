extends SceneTree
## A box as data (box.gd), the fixed dice, the look back, and the 150 boxes with known rolls.

const Check = preload("res://tests/check.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const Box = preload("res://scripts/box.gd")
const Boards = preload("res://scripts/boards.gd")

var t := Check.new()
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 20270101
	_random_boxes()
	_refusals()
	_revive()
	_boards()
	t.finish(self, "box")


## Random play to the end: nothing ever breaks a rule, and the look back adds up.
func _random_boxes() -> void:
	for k in 600:
		var size: int = Rules.SIZES[k % 3]
		var b := Box.open(size, k + 1)
		var before := Rules.full(size)
		while not Box.over(b):
			b = Box.throw(b, 1 if Rules.can_take_one(Box.standing(b)) and rng.randf() < 0.5 else 2)
			t.that(Box.waiting(b), "a throw waits for plates")
			t.that(Box.total(b) == Dice.total(k + 1, b["turns"].size() - 1, int(b["turns"][-1][0])), "the dice come from the seed alone")
			if Box.over(b):
				break
			var ways := Rules.ways(size, Box.standing(b), Box.total(b))
			var sum := Box.total(b)
			b = Box.put_down(b, ways[rng.randi_range(0, ways.size() - 1)])
			t.that(Rules.points(before) - Rules.points(Box.standing(b)) == sum, "exactly the roll goes down")
			before = Box.standing(b)
		var a := Box.account(b)
		t.that(absf(a["start"] + a["dice"] + a["choices"] - a["left"]) < 1e-9, "start + dice + choices = left")
		t.that(a["choices"] >= 0.0 and a["lines"].size() == b["turns"].size(), "choices can only cost")
		t.that((a["worst"] < 0) == (a["choices"] < 0.005 * a["lines"].size() and a["lines"].all(func(l: Dictionary) -> bool: return l["cost"] <= 0.005)), "the worst turn is named when there is one")
		for l in a["lines"]:
			t.that(l["down"] == 0 or l["cost"] - l["by_dice"] > 0.0 or l["down"] == l["best"] or absf(l["cost"] - l["by_dice"]) < 1e-9, "a better way costs nothing")
	var sum_dice := 0.0
	for s in 2000:  # the best player pays nothing, and the dice even out
		var b := Box.open(9, 50000 + s)
		while not Box.over(b):
			b = Box.throw(b, Rules.best_dice(9, Box.standing(b)))
			if not Box.over(b):
				b = Box.put_down(b, Rules.best_way(9, Box.standing(b), Box.total(b)))
		var a := Box.account(b)
		t.that(a["choices"] < 1e-9 and a["worst"] == -1, "the best choices cost nothing")
		t.that(a["left"] == Box.master(9, 50000 + s), "the harbour master plays these dice")
		sum_dice += a["dice"]
	t.that(absf(sum_dice / 2000.0) < 0.9, "the dice even out (%.2f)" % (sum_dice / 2000.0))


func _refusals() -> void:
	var b := Box.open(9, 3)
	t.that(Box.put_down(b, 1) == b, "nothing goes down before a roll")
	t.that(Box.throw(b, 1) == b, "no single die while 7 and higher stand")
	var r := Box.throw(b, 2)
	t.that(Box.throw(r, 2) == r, "no second roll before plates are down")
	for g in [0, 511, 1 << 11]:
		t.that(Box.put_down(r, g) == r, "plates must make the roll (%d)" % g)
	t.that(b["turns"].is_empty(), "a box is never changed, only answered by a new one")
	t.that(Box.back(r) == r, "live dice cannot be taken back")


func _revive() -> void:
	for s in 60:
		var b := Box.open(Rules.SIZES[s % 3], s + 9)
		for _k in s % 7:
			if not Box.over(b):
				b = Box.throw(b, 2)
				if not Box.over(b):
					b = Box.put_down(b, Rules.best_way(b["size"], Box.standing(b), Box.total(b)))
		t.that(Box.revive(JSON.parse_string(JSON.stringify(b))) == b, "a box survives a file")
	var good := Box.throw(Box.open(9, 3), 2)
	for bad in [null, 5, [], {}, {"size": 11, "seed": 1, "turns": []}, {"size": 9, "seed": 1.5, "turns": []}, {"size": 9, "seed": 1, "turns": 3},
			{"size": 9, "seed": 1, "turns": [[2, 511]]}, {"size": 9, "seed": 1, "turns": [[1, 0]]}, {"size": 9, "seed": 1, "turns": [[2, 0], [2, 0]]},
			{"size": 9, "seed": 1, "turns": [[3, 0]]}, {"size": 9, "seed": 1, "turns": ["x"]}, {"size": 9, "seed": NAN, "turns": []}]:
		t.that(Box.revive(bad).is_empty(), "no box from %s" % str(bad))
	t.that(not good["turns"].is_empty(), "the good one is good")


func _boards() -> void:
	t.that(Boards.count() == 150, "150 boards")
	var seen := {}
	for i in Boards.count():
		var b := Boards.open(i)
		t.that(b["rolls"].reduce(func(a: int, r: int) -> int: return a + r, 0) == Rules.points(Rules.full(b["size"])), "board %d: the rolls use every plate" % i)
		t.that(b["rolls"].all(func(r: int) -> bool: return r >= 2 and r <= 12), "board %d: rolls of two dice" % i)
		var all := Rules.routes(b["size"], Rules.full(b["size"]), b["rolls"], 0)
		t.that(all > 0, "board %d can be shut" % i)
		var key := str([b["size"], b["rolls"]])
		t.that(not seen.has(key), "board %d is new" % i)
		seen[key] = true
		# follow the hint to the end
		while not Box.over(b):
			b = Box.throw(b, 2)
			var way := Rules.safe_way(b["size"], Box.standing(b), b["rolls"], b["turns"].size() - 1)
			t.that(way > 0, "board %d: the hint knows the way" % i)
			t.that(Boards.safe_ways(b)[0] >= 1 and Boards.safe_ways(b)[0] <= Boards.safe_ways(b)[1], "board %d: good ways are counted" % i)
			if way == 0:
				break
			b = Box.put_down(b, way)
		t.that(Box.shut(b), "board %d is shut by the hint" % i)
		t.that(Boards.resume(i, JSON.parse_string(JSON.stringify(b["turns"]))) == b, "board %d comes back" % i)
		var once := Box.back(b)
		t.that(once["turns"].size() == b["turns"].size() - 1 and Box.waiting(once), "one roll back")
	t.that(Boards.resume(5, [[2, 99999]]) == Boards.open(5) and Boards.resume(5, "x") == Boards.open(5), "junk opens a fresh board")
