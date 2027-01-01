extends SceneTree
## The hint (scripts/solver.gd): from every position of whole solutions and from random play its advice is true: after
## the trip it names the garden can still be finished, also when it is rolled there by hand, and when it says that
## nothing helps any more a plain search without any shortcuts agrees. In four parts that run at the same time.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Solver = preload("res://scripts/solver.gd")

var part := 0
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	for i in Gardens.count():
		if i % 4 == part:
			to_the_end(i)
			if i % 12 == part:
				lost_ways(i)
	print("checks=%d failures=%d part %d" % [checks, failures, part])
	quit(1 if failures > 0 else 0)


func to_the_end(i: int) -> void:
	var g := Gardens.open(i)
	var boxes: int = g["start"]
	var man: int = g["man"]
	var past := []
	var trips := 0
	while boxes != g["goals"] and trips < 120:
		var a := Solver.advise(g, boxes, man, past)
		expect(a["do"] == "roll", "%d: there is a way on" % i)
		if a["do"] != "roll":
			return
		var by_hand := Garden.trips(g, boxes, man, a["from"])
		expect(by_hand.has(a["to"]), "%d: the trip can be made by hand" % i)
		var end := Garden.perform(g, boxes, man, a["pushes"])
		expect(not end["steps"].is_empty() and end["boxes"] == (boxes ^ a["from"]) | a["to"], "%d: it ends where the ring is" % i)
		past.append([boxes, man])
		boxes = end["boxes"]
		man = end["man"]
		trips += 1
	expect(boxes == g["goals"], "%d is finished by asking (%d trips)" % [i, trips])


## Random trips until nothing helps any more.
func lost_ways(i: int) -> void:
	var g := Gardens.open(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = i
	for _round in 3:
		var boxes: int = g["start"]
		var man: int = g["man"]
		var past := []
		for _k in 12:
			var all := Garden.each(boxes)
			var box: int = all[rng.randi_range(0, all.size() - 1)]
			var ways := Garden.trips(g, boxes, man, box)
			if ways.is_empty():
				continue
			past.append([boxes, man])
			var end := Garden.perform(g, boxes, man, ways[ways.keys()[rng.randi_range(0, ways.size() - 1)]])
			boxes = end["boxes"]
			man = end["man"]
			if boxes == g["goals"]:
				break
			var a := Solver.advise(g, boxes, man, past)
			if a["do"] == "back":
				if Garden.count(g["floor"]) < 24 and Garden.count(boxes) < 4:
					expect(not _plain_search(g, boxes, man), "%d: nothing helps, says a plain search too" % i)
				var then: Array = past[past.size() - a["steps"]]
				expect(a["steps"] >= 1 and Solver.solve(g, then[0], then[1])["found"], "%d: back to where it can be finished" % i)
				if a["steps"] > 1:
					var later: Array = past[past.size() - a["steps"] + 1]
					expect(not Solver.solve(g, later[0], later[1])["found"], "%d: and not farther than needed" % i)
				break


## No dead squares, no wedged pumpkins: every push that the rules allow.
func _plain_search(g: Dictionary, boxes: int, man: int) -> bool:
	var todo := [[boxes, man]]
	var seen := {}
	while not todo.is_empty():
		var now: Array = todo.pop_back()
		if now[0] == g["goals"]:
			return true
		var can := Garden.reach(g, now[0], now[1])
		var key := "%d %d" % [now[0], can & -can]
		if seen.has(key):
			continue
		seen[key] = true
		for b in Garden.each(now[0]):
			for d in 4:
				if Garden.go(can, d) & b and Garden.go(b, d) & g["floor"] & ~now[0]:
					todo.append([(now[0] ^ b) | Garden.go(b, d), b])
	return false
