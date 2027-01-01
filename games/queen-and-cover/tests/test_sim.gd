extends SceneTree
## The board (scripts/sim.gd): the opening rack is legal; the same stroke always ends the same way; nothing leaves the
## board or overlaps; energy only falls; a piece struck straight at a corner goes down; rails and blows keep what they
## should; a piece that comes back finds room; and 400 random strokes come to rest.

const Sim = preload("res://scripts/sim.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("sim test watchdog")
		quit(1))
	rack()
	same_every_time()
	straight_in()
	rails()
	blows()
	comes_back()
	random_strokes()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _overlap(s) -> float:
	var most := 0.0
	for i in Sim.COUNT:
		for j in i:
			if s.on[i] == 1 and s.on[j] == 1:
				most = maxf(most, Sim.radius(i) + Sim.radius(j) - s.pos[i].distance_to(s.pos[j]))
	return most


func _energy(s) -> float:
	var e := 0.0
	for i in Sim.COUNT:
		if s.on[i] == 1:
			e += s.vel[i].length_squared() * (Sim.MASS if i == 0 else 1.0)
	return e


func rack() -> void:
	var s := Sim.new()
	s.rack()
	expect(_overlap(s) <= 0.0, "nothing overlaps in the opening (%.4f)" % _overlap(s))
	expect(s.on.count(1) == 19 and s.on[0] == 0, "nineteen pieces, no striker")
	expect(s.pos[Sim.QUEEN] == Vector2(37, 37), "the queen is in the middle")
	var far := 0.0
	for i in range(1, 20):
		far = maxf(far, s.pos[i].distance_to(Vector2(37, 37)))
	expect(far < 9.0, "all inside the circle (%.2f)" % far)


func same_every_time() -> void:
	var ends: Array = []
	for k in 3:
		var s := Sim.new()
		s.rack()
		s.tracing = k == 1
		s.strike(Vector2(35, Sim.BASE), 0.03, 1.0)
		s.finish()
		ends.append([s.pos, s.on, s.fell.duplicate()])
	expect(ends[0] == ends[1] and ends[1] == ends[2], "the same stroke, the same end, traced or not")
	var s2 := Sim.new()
	s2.rack()
	s2.strike(Vector2(35, Sim.BASE), 0.03, 1.0)
	s2.finish()
	var moved := 0
	for i in range(1, 20):
		if s2.on[i] == 0 or s2.pos[i].distance_to(Vector2(37, 37)) > 11.0:
			moved += 1
	expect(moved >= 6, "a hard opening breaks the circle (%d pieces out of it)" % moved)


func _one(at: Vector2) -> Object:
	var s := Sim.new()
	s.on.fill(0)
	s.on[1] = 1
	s.pos[1] = at
	return s


func straight_in() -> void:
	for c in [0, 1]:  # the two far corners
		for at in [Vector2(20, 30), Vector2(37, 25), Vector2(50, 20)]:
			var s = _one(at)
			var hole: Vector2 = Sim.pockets()[c]
			var ghost: Vector2 = at - (hole - at).normalized() * (Sim.COIN + Sim.STRIKER)
			for x in [18.0, 37.0, 56.0]:
				var from := Vector2(x, Sim.BASE)
				var go: Vector2 = ghost - from
				if go.normalized().dot((hole - at).normalized()) < 0.5:
					continue
				s.on[1] = 1
				s.pos[1] = at
				s.strike(from, go.angle() + PI / 2.0, 0.6)
				s.finish()
				expect(1 in s.fell and s.touched == 1, "from %d a piece at %s goes to corner %d" % [x, str(at), c])
	var t = _one(Vector2(37, 20))
	t.strike(Vector2(37, Sim.BASE), 0.0, 0.0)
	t.finish()
	expect(t.fell.is_empty() and t.pos[1] == Vector2(37, 20) and t.touched == -1, "the softest stroke does not reach it")


func rails() -> void:
	var s := Sim.new()
	s.on.fill(0)
	s.strike(Vector2(37, Sim.BASE), 0.0, 0.8)
	var before := 0.0
	var turned := false
	while s.is_moving():
		before = absf(s.vel[0].y)
		s.step()
		if not turned and s.vel[0].y > 0.0:
			turned = true
			expect(absf(s.vel[0].y / before - Sim.RAIL_KEEP) < 0.02, "a rail keeps its share (%.3f)" % (s.vel[0].y / before))
			expect(s.events.size() == 1 and s.events[0][0] == "rail", "and is heard")
	expect(turned, "the striker came back from the far rail")
	s.strike(Vector2(37, Sim.BASE), atan2(3.5 - 37.0, Sim.BASE - 3.5), 0.9)
	s.finish()
	expect(0 in s.fell, "the striker itself can go down")


func blows() -> void:
	var s = _one(Vector2(37, 40))
	s.strike(Vector2(37, Sim.BASE), 0.0, 0.5)
	while s.touched < 0:
		s.step()
	var m: float = s.vel[0].y * Sim.MASS + s.vel[1].y
	expect(s.vel[1].y < s.vel[0].y and s.vel[0].y < 0.0, "the piece runs ahead of the heavier striker")
	expect(m < 0.0 and absf(s.vel[1].x) < 0.001, "straight on, it goes straight")


func comes_back() -> void:
	var s := Sim.new()
	s.rack()
	for i in [3, 12, Sim.QUEEN]:
		s.on[i] = 0
	for i in [Sim.QUEEN, 3, 12]:
		s.bring_back(i)
		expect(_overlap(s) <= 0.0, "a piece comes back without touching another")
	expect(s.pos[Sim.QUEEN].distance_to(Vector2(37, 37)) < 0.01 and s.pos[12].distance_to(Vector2(37, 37)) < 14.0, "as near to the middle as there is room")


func random_strokes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var s := Sim.new()
	s.rack()
	var longest := 0.0
	var inside := Rect2(Vector2.ZERO, Vector2.ONE * Sim.SIZE)
	for n in 400:
		if s.on.count(1) < 6:
			s.rack()
		var at := Vector2(rng.randf_range(Sim.LEFT, Sim.RIGHT), Sim.BASE)
		if not s.is_free(at, Sim.STRIKER):
			continue
		s.strike(at, rng.randf_range(-PI, PI), rng.randf())
		var t := 0.0
		var e := _energy(s)
		var worst := 0.0
		while s.is_moving() and t < 30.0:
			t += s.step()
			var now := _energy(s)
			expect(now <= e + 0.01, "stroke %d: nothing gains energy (%.3f after %.3f)" % [n, now, e])
			e = now
			if s.steps % 20 == 0:
				worst = maxf(worst, _overlap(s))
		longest = maxf(longest, t)
		expect(not s.is_moving(), "stroke %d comes to rest" % n)
		expect(_overlap(s) < 0.06 and worst < 0.5, "stroke %d: discs do not lie in each other (%.3f, %.3f on the way)" % [n, _overlap(s), worst])
		for i in Sim.COUNT:
			expect(inside.grow(-Sim.radius(i) + 0.01).has_point(s.pos[i]) or s.on[i] == 0, "stroke %d: disc %d is on the board" % [n, i])
		s.on[0] = 0
	expect(longest < 7.0, "the longest stroke takes %.1f s" % longest)
