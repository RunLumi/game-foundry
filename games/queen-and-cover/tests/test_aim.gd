extends SceneTree
## The aiming line (scripts/aim.gd) promises what the stroke then does: on 600 boards and lines the piece it points at
## is the piece that is struck, it leaves in the direction of the arrow, and a cross means the striker goes down.
## Left out: a touch thinner than a hundredth of a piece, and the direction of a piece that leans on another one.

const Sim = preload("res://scripts/sim.gd")
const Aim = preload("res://scripts/aim.gd")

var checks := 0
var failures := 0
var before: Array = []  # where the pieces lay


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


## Does the line pass a piece so narrowly that a step of the sums may miss it?
func _grazes(s, _from: Vector2, _angle: float, p: Dictionary) -> bool:
	for k in p["line"].size() - 1:
		for i in range(1, Sim.COUNT):
			if before[i] == Vector2.INF:
				continue
			var near := Geometry2D.get_closest_point_to_segment(before[i], p["line"][k], p["line"][k + 1] + (p["line"][k + 1] - p["line"][k]).normalized() * 3.0)
			if absf(near.distance_to(before[i]) - Sim.STRIKER - Sim.COIN) < 0.03:
				return true
	return false


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var hits := 0
	var banks := 0
	var falls := 0
	for n in 600:
		var s := Sim.new()
		s.on.fill(0)
		for i in range(1, rng.randi_range(4, 12)):
			for _try in 30:
				var at := Vector2(rng.randf_range(4, 70), rng.randf_range(4, 70))
				if s.is_free(at, Sim.COIN) and Sim.pockets().all(func(h: Vector2) -> bool: return h.distance_to(at) > 6.0):
					s.pos[i] = at
					s.on[i] = 1
					break
		var from := Vector2(rng.randf_range(Sim.LEFT, Sim.RIGHT), Sim.BASE)
		if not s.is_free(from, Sim.STRIKER):
			continue
		var angle := rng.randf_range(-1.3, 1.3)
		var p := Aim.path(s, from, Vector2(0, -1).rotated(angle))
		before = range(Sim.COUNT).map(func(i: int) -> Vector2: return s.pos[i] if s.on[i] == 1 and i > 0 else Vector2.INF)
		s.strike(from, angle, 1.0)
		var leans: bool = p["hit"] >= 0 and range(1, Sim.COUNT).any(func(j: int) -> bool: return j != p["hit"] and s.on[j] == 1 and s.pos[j].distance_to(s.pos[p["hit"]]) < 2.0 * Sim.COIN + 1.0)
		var moved := Vector2.ZERO
		while s.is_moving() and s.touched < 0 and s.on[0] == 1:
			s.step()
			if s.touched >= 0:
				moved = s.vel[s.touched].normalized()
		if _grazes(s, from, angle, p):
			continue
		if p["falls"]:
			falls += 1
			expect(s.on[0] == 0, "%d: a cross, and the striker goes down" % n)
		elif p["hit"] >= 0:
			hits += 1
			banks += 1 if p["line"].size() > 2 else 0
			if s.touched != p["hit"]:
				print(n, " line ", p["line"], " met ", before[s.touched], " meant ", before[p["hit"]], " striker ", s.pos[0])
			expect(s.touched == p["hit"], "%d: the line ends at piece %d and the striker meets %d" % [n, p["hit"], s.touched])
			if s.touched == p["hit"] and not leans:
				expect(moved.dot(p["out"]) > 0.93, "%d: it leaves along the arrow (%.3f)" % [n, moved.dot(p["out"])])
		for q in p["line"]:
			expect(Rect2(0, 0, Sim.SIZE, Sim.SIZE).has_point(q), "%d: the line stays on the board" % n)
	expect(hits > 300 and banks > 20 and falls > 5, "enough of each kind (%d, %d off a rail, %d down)" % [hits, banks, falls])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
