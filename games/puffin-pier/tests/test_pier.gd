extends SceneTree
## The pier's tables (scripts/pier.gd): thirty of them; each is itself turned round; no two are the same,
## also not one against another turned left to right; every post and bar keeps the two serve spots and the
## two mallet homes free; every place a whole puck can lie on the near half can be reached by a mallet that
## may stand there; the skill of the birds rises from table to table (late and aim fall, legs rise).
## Prints checks=N failures=M; exits 1 on any failure.

const Sim = preload("res://scripts/sim.gd")
const Pier = preload("res://scripts/pier.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("pier test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	test_count_and_turning()
	test_all_different()
	test_serve_spots_and_homes_free()
	test_every_puck_can_be_reached()
	test_skill_rises()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _turned(p: Vector2) -> Vector2:
	return Vector2(Sim.W, Sim.H) - p


func _has_post(list: Array, p: Vector2, r: float, bell: bool) -> bool:
	for post in list:
		if (post[0] as Vector2).distance_to(p) < 0.01 and absf(float(post[1]) - r) < 0.01 and bool(post[2]) == bell:
			return true
	return false


func _has_bar(list: Array, a: Vector2, b: Vector2, r: float) -> bool:
	for bar in list:
		var same_way: bool = (bar[0] as Vector2).distance_to(a) < 0.01 and (bar[1] as Vector2).distance_to(b) < 0.01
		var other_way: bool = (bar[0] as Vector2).distance_to(b) < 0.01 and (bar[1] as Vector2).distance_to(a) < 0.01
		if (same_way or other_way) and absf(float(bar[2]) - r) < 0.01:
			return true
	return false


## A table as text, sorted, so two tables can be compared; mirrored turns every x round the middle.
func _signature(i: int, mirror: bool) -> String:
	var lay: Dictionary = Pier.layout(i)
	var parts: Array = []
	for post in lay["posts"]:
		var p: Vector2 = post[0]
		if mirror:
			p.x = Sim.W - p.x
		parts.append("p %.2f %.2f %.2f %s" % [p.x, p.y, float(post[1]), str(post[2])])
	for bar in lay["bars"]:
		var a: Vector2 = bar[0]
		var b: Vector2 = bar[1]
		if mirror:
			a.x = Sim.W - a.x
			b.x = Sim.W - b.x
		var ends: Array = ["%.2f,%.2f" % [a.x, a.y], "%.2f,%.2f" % [b.x, b.y]]
		ends.sort()
		parts.append("b %s %s %.2f" % [ends[0], ends[1], float(bar[2])])
	parts.sort()
	var out := ""
	for part in parts:
		out += str(part) + "\n"
	return out


func test_count_and_turning() -> void:
	expect(Pier.count() == 30, "there are thirty tables (%d)" % Pier.count())
	var bad := 0
	for i in Pier.count():
		var lay: Dictionary = Pier.layout(i)
		for post in lay["posts"]:
			if not _has_post(lay["posts"], _turned(post[0]), float(post[1]), bool(post[2])):
				bad += 1
		for bar in lay["bars"]:
			if not _has_bar(lay["bars"], _turned(bar[1]), _turned(bar[0]), float(bar[2])):
				bad += 1
	expect(bad == 0, "each table is itself when turned round (%d parts that are not)" % bad)


func test_all_different() -> void:
	var sigs: Array = []
	var mirrors: Array = []
	for i in Pier.count():
		sigs.append(_signature(i, false))
		mirrors.append(_signature(i, true))
	var same := 0
	var mirror_same := 0
	for i in Pier.count():
		for j in range(i + 1, Pier.count()):
			if sigs[i] == sigs[j]:
				same += 1
			if sigs[i] == mirrors[j]:
				mirror_same += 1
	expect(same == 0, "no two tables are the same (%d pairs)" % same)
	expect(mirror_same == 0, "no table is another one turned left to right (%d pairs)" % mirror_same)


func test_serve_spots_and_homes_free() -> void:
	var spots: Array = [Vector2(50, 109), Vector2(50, 41)]
	var homes: Array = [Vector2(50, 134), Vector2(50, 16)]
	var bad := 0
	var first := ""
	for i in Pier.count():
		var lay: Dictionary = Pier.layout(i)
		for post in lay["posts"]:
			var c: Vector2 = post[0]
			var r: float = post[1]
			for spot in spots:
				if (spot as Vector2).distance_to(c) < r + Sim.PUCK:
					bad += 1
					first = first if first != "" else "table %d post %s" % [i, c]
			for home in homes:
				if (home as Vector2).distance_to(c) < r + Sim.MALLET:
					bad += 1
					first = first if first != "" else "table %d post %s (home)" % [i, c]
		for bar in lay["bars"]:
			var a: Vector2 = bar[0]
			var b: Vector2 = bar[1]
			var r2: float = bar[2]
			for spot in spots:
				if Geometry2D.get_closest_point_to_segment(spot, a, b).distance_to(spot) < r2 + Sim.PUCK:
					bad += 1
					first = first if first != "" else "table %d bar %s-%s" % [i, a, b]
			for home in homes:
				if Geometry2D.get_closest_point_to_segment(home, a, b).distance_to(home) < r2 + Sim.MALLET:
					bad += 1
					first = first if first != "" else "table %d bar %s-%s (home)" % [i, a, b]
	expect(bad == 0, "every post and bar leaves the serve spots and mallet homes free (%d, first %s)" % [bad, first])


## A mallet that may stand (clamp_mallet leaves it alone) and touches the puck, from some direction.
func _reachable(sim: Sim, p: Vector2) -> bool:
	var reach: float = Sim.MALLET + Sim.PUCK
	for k in 180:
		var m := p + Vector2.from_angle(TAU * k / 180.0) * (reach - 0.05)
		if sim.clamp_mallet(0, m).distance_to(m) <= 0.01:
			return true
	return false


## The same for either side: a puck the air has carried over the middle is the other side's.
func _reachable_any(sim: Sim, p: Vector2) -> bool:
	return _reachable(sim, p) or _reachable(sim, Vector2(Sim.W, Sim.H) - p)


## Where the air has carried a puck that nobody touched for eight seconds.
func _after_air(i: int, p: Vector2) -> Vector2:
	var sim := Sim.new()
	sim.setup(Pier.layout(i), 170.0)
	sim.puck = p
	sim.vel = Vector2.ZERO
	sim.served = -1
	for _k in 960:
		sim.step()
	return sim.puck


func test_every_puck_can_be_reached() -> void:
	var checked := 0
	var unreachable := 0
	var first := ""
	for i in Pier.count():
		var sim := Sim.new()
		sim.setup(Pier.layout(i), 170.0)
		for x in range(5, 96, 5):
			for y in range(80, 146, 5):
				var p := Vector2(x, y)
				if sim.inside(p).distance_to(p) > 0.01:
					continue  # a puck cannot lie there whole
				checked += 1
				if not _reachable(sim, p) and not _reachable_any(sim, _after_air(i, p)):
					unreachable += 1
					if first == "":
						first = "table %d at %s" % [i, p]
	expect(checked > 1000, "the grid has many places a whole puck can lie on the near half (%d)" % checked)
	expect(unreachable == 0, "every place a whole puck can lie on the near half can be reached (%d of %d, first %s)" % [unreachable, checked, first])


func test_skill_rises() -> void:
	var bad := 0
	for i in range(Pier.count() - 1):
		var a: Dictionary = Pier.skill(i)
		var b: Dictionary = Pier.skill(i + 1)
		if float(b["late"]) > float(a["late"]) + 0.000001 or float(b["aim"]) > float(a["aim"]) + 0.000001 or float(b["legs"]) < float(a["legs"]) - 0.000001:
			bad += 1
	expect(bad == 0, "late and aim fall and legs rise from each table to the next (%d breaks)" % bad)
	var first: Dictionary = Pier.skill(0)
	var last: Dictionary = Pier.skill(Pier.count() - 1)
	expect(float(last["late"]) < float(first["late"]) and float(last["aim"]) < float(first["aim"]) and float(last["legs"]) > float(first["legs"]),
		"the last table's bird is quicker and surer than the first")
