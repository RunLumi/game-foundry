extends SceneTree
## Physics (scripts/sim.gd): the same start and targets give the same rally; a puck at many speeds and
## directions leaves the table only through a goal, is never NaN, never overlaps a post, bar or mallet and
## never goes above top speed; mallets keep their speed, their half and clear of posts; a goal counts once
## for the other side; a puck by the rail beside a goal does not score; a resting puck drifts off the rails;
## a mallet pressing the puck into a rail or corner never pushes it off the table; serve and help; pack and
## unpack round trip through JSON; unpack refuses garbage and leaves the sim unchanged.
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
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("sim test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	test_determinism()
	test_puck_stays_on_table()
	test_mallets_obey_rules()
	test_goals_score_for_other_side()
	test_rail_beside_goal_does_not_score()
	test_resting_puck_drifts_off_rails()
	test_pressed_puck_stays_on_table()
	test_serve()
	test_help()
	test_pack_round_trip()
	test_unpack_refuses_garbage()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _new_sim(table: int, speed: float = 170.0) -> Sim:
	var sim := Sim.new()
	sim.setup(Pier.layout(table), speed)
	return sim


## Mallets back at their homes and not moving, away from any puck placed by a test.
func _home_mallets(sim: Sim) -> void:
	sim.mallet = [Vector2(50.0, 134.0), Vector2(50.0, 16.0)]
	sim.target = sim.mallet.duplicate()
	sim.mallet_vel = [Vector2.ZERO, Vector2.ZERO]


## Mallets parked far from the middle of the table, so a test's puck can run straight through.
func _parked_mallets(sim: Sim) -> void:
	sim.mallet = [Vector2(10.0, 134.0), Vector2(90.0, 16.0)]
	sim.target = sim.mallet.duplicate()
	sim.mallet_vel = [Vector2.ZERO, Vector2.ZERO]


## Targets that wander over both halves, the same for the same step number.
func _drive(sim: Sim, k: int) -> void:
	sim.target[0] = Vector2(50.0 + 30.0 * sin(k * 0.02), 120.0 + 15.0 * cos(k * 0.013))
	sim.target[1] = Vector2(50.0 + 30.0 * cos(k * 0.017), 30.0 + 15.0 * sin(k * 0.011))


## How far the puck sits inside a post, bar or mallet (positive) or the least it clears them by (negative).
func _worst_overlap(sim: Sim) -> float:
	var worst := -INF
	for post in sim.posts:
		worst = maxf(worst, (float(post[1]) + Sim.PUCK) - sim.puck.distance_to(post[0]))
	for bar in sim.bars:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(sim.puck, bar[0], bar[1])
		worst = maxf(worst, float(bar[2]) + Sim.PUCK - sim.puck.distance_to(near))
	for s in 2:
		worst = maxf(worst, float(sim.mallet_r[s]) + Sim.PUCK - sim.puck.distance_to(sim.mallet[s]))
	return worst


## Off the table, except in a goal's mouth on its way in (it scores a few millimetres later).
func _outside(p: Vector2) -> bool:
	if absf(p.x - Sim.W / 2.0) < Sim.GOAL_HALF and (p.y > Sim.H or p.y < 0.0):
		return false
	return p.x < 0.0 or p.x > Sim.W or p.y < 0.0 or p.y > Sim.H


## The caller serves after a goal, as main.gd does: the scorer concedes the serve.
func _after_goal(sim: Sim) -> void:
	for e in sim.events:
		if e[0] == "goal0":
			sim.serve(1)
		elif e[0] == "goal1":
			sim.serve(0)


## Steps until a goal is scored (or `steps` pass). Returns the goal kinds of that step: [] if none.
func _until_goal(sim: Sim, steps: int) -> Array:
	var kinds: Array = []
	for _k in steps:
		sim.step()
		for e in sim.events:
			if str(e[0]).begins_with("goal"):
				kinds.append(str(e[0]))
		if not kinds.is_empty():
			break
	return kinds


func _rail_gap(p: Vector2) -> float:
	return minf(minf(p.x, Sim.W - p.x), minf(p.y, Sim.H - p.y))


func test_determinism() -> void:
	var a := _new_sim(6)
	var b := _new_sim(6)
	a.serve(0)
	b.serve(0)
	var start: Vector2 = a.puck
	for k in 5000:
		_drive(a, k)
		_drive(b, k)
		a.step()
		b.step()
	expect(a.pack() == b.pack(), "the same setup and targets give the same rally after 5000 steps")
	expect(a.ticks == 5000 and a.puck != start, "the rally really ran 5000 steps and the puck moved")


func test_puck_stays_on_table() -> void:
	var tables := [0, 9, 18, 29]
	var places := [Vector2(50, 75), Vector2(20, 100), Vector2(80, 40), Vector2(30, 30), Vector2(70, 120), Vector2(10, 60)]
	var fractions := [0.1, 0.4, 0.7, 1.0]
	var runs := 0
	var goal_exits := 0
	var bad_exit := 0
	var nan_runs := 0
	var speed_bad := 0
	var overlap_worst := -INF
	var first_fail := ""
	for t in tables:
		for place in places:
			for f in fractions:
				for k in 72:
					runs += 1
					var sim := _new_sim(t)
					sim.puck = sim.inside(place)
					sim.vel = Vector2.from_angle(TAU * k / 72.0) * (f * sim.top_speed)
					for step_no in 360:
						sim.step()
						var scored := false
						for e in sim.events:
							if str(e[0]).begins_with("goal"):
								scored = true
						if not sim.puck.is_finite():
							nan_runs += 1
							if first_fail == "":
								first_fail = "NaN: table %d place %s fraction %.1f direction %d step %d" % [t, place, f, k, step_no]
							break
						if sim.vel.length() > sim.top_speed + 0.001:
							speed_bad += 1
						var overlap := _worst_overlap(sim)
						overlap_worst = maxf(overlap_worst, overlap)
						if overlap > 0.6 and first_fail == "":
							first_fail = "overlap %.2f: table %d place %s fraction %.1f direction %d step %d" % [overlap, t, place, f, k, step_no]
						if scored:
							goal_exits += 1
							break
						if _outside(sim.puck):
							bad_exit += 1
							if first_fail == "":
								first_fail = "left the table: table %d place %s fraction %.1f direction %d step %d" % [t, place, f, k, step_no]
							break
	expect(runs == 4 * 6 * 4 * 72, "the sweep ran every start (%d)" % runs)
	expect(nan_runs == 0, "the puck is never NaN (%d runs) %s" % [nan_runs, first_fail])
	expect(bad_exit == 0, "the puck never leaves the table except through a goal (%d runs) %s" % [bad_exit, first_fail])
	expect(overlap_worst <= 0.6, "the puck never overlaps a post, bar or mallet by more than 0.6 (worst %.2f) %s" % [overlap_worst, first_fail])
	expect(speed_bad == 0, "the puck never goes faster than top speed (%d steps over)" % speed_bad)
	expect(goal_exits > 0, "some shots do end in a goal (%d)" % goal_exits)


func test_mallets_obey_rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worst_speed := -INF
	var half_bad := 0
	var edge_bad := 0
	var post_worst := -INF
	for t in [1, 5, 11, 18]:
		var sim := _new_sim(t)
		for k in 3000:
			if k % 60 == 0:
				for s in 2:
					sim.target[s] = Vector2(rng.randf_range(0.0, Sim.W), rng.randf_range(0.0, Sim.H))
			var before: Array = sim.mallet.duplicate()
			sim.step()
			for s in 2:
				var m: Vector2 = sim.mallet[s]
				var r: float = sim.mallet_r[s]
				worst_speed = maxf(worst_speed, (before[s] as Vector2).distance_to(m) - Sim.MALLET_SPEED * Sim.STEP)
				if (s == 0 and m.y < Sim.H / 2.0 + r - 0.05) or (s == 1 and m.y > Sim.H / 2.0 - r + 0.05):
					half_bad += 1
				if m.x < r - 0.05 or m.x > Sim.W - r + 0.05:
					edge_bad += 1
				for post in sim.posts:
					post_worst = maxf(post_worst, float(post[1]) + r - m.distance_to(post[0]))
				for bar in sim.bars:
					var near: Vector2 = Geometry2D.get_closest_point_to_segment(m, bar[0], bar[1])
					post_worst = maxf(post_worst, float(bar[2]) + r - m.distance_to(near))
			_after_goal(sim)  # a serve moves the mallets: measured above, not counted as a move
	expect(worst_speed <= 0.0001, "a mallet never moves faster than MALLET_SPEED (worst excess %.4f)" % worst_speed)
	expect(half_bad == 0, "a mallet never leaves its half (%d)" % half_bad)
	expect(edge_bad == 0, "a mallet stays on the table (%d)" % edge_bad)
	expect(post_worst <= 0.05, "a mallet never overlaps a post or bar (worst %.3f)" % post_worst)


func test_goals_score_for_other_side() -> void:
	var near := _new_sim(0)
	_parked_mallets(near)
	near.puck = Vector2(50, 120)
	near.vel = Vector2(0, 170)
	var kinds := _until_goal(near, 300)
	expect(kinds == ["goal1"] and near.goals == [0, 1], "a puck through the near goal scores once for the far side (%s, %s)" % [str(kinds), str(near.goals)])
	var far := _new_sim(0)
	_parked_mallets(far)
	far.puck = Vector2(50, 30)
	far.vel = Vector2(0, -170)
	kinds = _until_goal(far, 300)
	expect(kinds == ["goal0"] and far.goals == [1, 0], "a puck through the far goal scores once for the near side (%s, %s)" % [str(kinds), str(far.goals)])


func test_rail_beside_goal_does_not_score() -> void:
	# Each shot reaches a rail beside a goal mouth first. No goal may fall until the bounce is seen and for
	# the 0.5 s after it, which is too short for the puck to cross to the other goal.
	var shots := [[Vector2(78, 120), Vector2(0, 170)], [Vector2(85, 120), Vector2(-20, 170)], [Vector2(72, 147), Vector2(0, 100)],
		[Vector2(28, 30), Vector2(0, -170)], [Vector2(15, 120), Vector2(30, 170)]]
	var scored := 0
	var no_bounce := 0
	for shot in shots:
		var sim := _new_sim(0)
		_parked_mallets(sim)
		sim.puck = shot[0]
		sim.vel = shot[1]
		var bounced := false
		var goal_seen := false
		for _k in 240:
			sim.step()
			for e in sim.events:
				if str(e[0]).begins_with("goal"):
					goal_seen = true
				if e[0] == "rail":
					bounced = true
			if bounced:
				break
		for _k in 60:
			sim.step()
			for e in sim.events:
				if str(e[0]).begins_with("goal"):
					goal_seen = true
		if goal_seen or sim.goals != [0, 0]:
			scored += 1
		if not bounced:
			no_bounce += 1
	expect(no_bounce == 0, "every shot reaches a rail beside a goal (%d did not)" % no_bounce)
	expect(scored == 0, "a puck that hits the rail beside a goal does not score (%d scored)" % scored)


func test_resting_puck_drifts_off_rails() -> void:
	var spots: Array = []
	for i in 12:
		var y := 20.0 + 9.0 * i
		spots.append(Vector2(Sim.PUCK + 0.5, y))
		spots.append(Vector2(Sim.W - Sim.PUCK - 0.5, y))
	spots.append_array([Vector2(6.5, 6.5), Vector2(93.5, 6.5), Vector2(6.5, 143.5), Vector2(93.5, 143.5)])
	for k in 12:
		spots.append(Vector2(24, 75) + Vector2.from_angle(TAU * k / 12.0) * 10.5)  # round the post at (24, 75)
	expect(spots.size() == 40, "there are 40 resting places (%d)" % spots.size())
	var stuck := 0
	var overlap_bad := 0
	var first_stuck := ""
	for p in spots:
		var sim := _new_sim(2)
		_home_mallets(sim)
		sim.puck = p
		sim.vel = Vector2.ZERO
		var done := false
		for _k in 600:
			sim.step()
			overlap_bad += 1 if _worst_overlap(sim) > 0.6 else 0
			if _rail_gap(sim.puck) >= 12.0:
				done = true
				break
		if not done:
			stuck += 1
			if first_stuck == "":
				first_stuck = str(p)
	expect(stuck == 0, "every resting puck drifts 12 units off the rails within 5 s (%d stuck, first at %s)" % [stuck, first_stuck])
	expect(overlap_bad == 0, "the drifting puck never overlaps a post (%d)" % overlap_bad)


func test_pressed_puck_stays_on_table() -> void:
	# [puck, side that presses, its mallet's start, its target]
	var cases := [
		[Vector2(6, 100), 0, Vector2(30, 100), Vector2(1, 100)],
		[Vector2(9, 141), 0, Vector2(30, 130), Vector2(1, 149)],
		[Vector2(94, 30), 1, Vector2(70, 30), Vector2(99, 30)],
		[Vector2(91, 9), 1, Vector2(70, 22), Vector2(99, 1)],
	]
	var out_steps := 0
	var nan_steps := 0
	for c in cases:
		var sim := _new_sim(0)
		var side: int = c[1]
		sim.mallet[side] = c[2]
		sim.mallet[1 - side] = Vector2(50, 16) if side == 0 else Vector2(50, 134)
		sim.target = sim.mallet.duplicate()
		sim.target[side] = c[3]
		sim.puck = c[0]
		sim.vel = Vector2.ZERO
		for _k in 360:
			sim.step()
			var p: Vector2 = sim.puck
			if not p.is_finite():
				nan_steps += 1
				break
			var in_mouth := absf(p.x - Sim.W / 2.0) < Sim.GOAL_HALF and (p.y < Sim.PUCK or p.y > Sim.H - Sim.PUCK)
			if not in_mouth and (p.x < Sim.PUCK - 0.01 or p.x > Sim.W - Sim.PUCK + 0.01 or p.y < Sim.PUCK - 0.01 or p.y > Sim.H - Sim.PUCK + 0.01):
				out_steps += 1
	expect(out_steps == 0, "a mallet pressing the puck into a rail or corner never pushes it off the table (%d steps)" % out_steps)
	expect(nan_steps == 0, "a pressed puck is never NaN (%d)" % nan_steps)


func test_serve() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var under := 0
	var wrong_half := 0
	var not_still := 0
	for k in 400:
		var sim := _new_sim(k % Pier.count())
		for s in 2:
			sim.mallet[s] = sim.clamp_mallet(s, Vector2(rng.randf_range(0.0, Sim.W), rng.randf_range(0.0, Sim.H)))
		var side := k % 2
		sim.serve(side)
		for s in 2:
			if sim.puck.distance_to(sim.mallet[s]) < float(sim.mallet_r[s]) + Sim.PUCK - 0.001:
				under += 1
		if (side == 0 and sim.puck.y <= Sim.H / 2.0) or (side == 1 and sim.puck.y >= Sim.H / 2.0):
			wrong_half += 1
		if sim.vel != Vector2.ZERO or sim.served != side:
			not_still += 1
	expect(under == 0, "serve never leaves the puck under a mallet (%d cases)" % under)
	expect(wrong_half == 0, "serve puts the puck on the served side's half (%d cases)" % wrong_half)
	expect(not_still == 0, "serve leaves the puck at rest and records the side (%d)" % not_still)
	var mine := _new_sim(0)
	mine.mallet = [Vector2(50, 109), Vector2(50, 41)]
	mine.serve(0)
	expect(mine.puck.distance_to(mine.mallet[0]) >= Sim.MALLET + Sim.PUCK and mine.puck.distance_to(mine.mallet[1]) >= Sim.MALLET + Sim.PUCK,
		"serve moves a mallet that stands on the serve spot")


func test_help() -> void:
	var bad := 0
	for side in 2:
		for amount in [0, 1, 2]:
			var sim := _new_sim(0)
			sim.help(side, amount)
			var other := 1 - side
			var ok := is_equal_approx(sim.goal_half[side], Sim.GOAL_HALF - 3.5 * amount) \
				and is_equal_approx(sim.mallet_r[side], Sim.MALLET + 1.25 * amount) \
				and is_equal_approx(sim.goal_half[other], Sim.GOAL_HALF) \
				and is_equal_approx(sim.mallet_r[other], Sim.MALLET)
			if not ok:
				bad += 1
	expect(bad == 0, "help makes only that side's goal smaller and its mallet bigger (%d wrong)" % bad)


func test_pack_round_trip() -> void:
	for t in [14, 18]:
		var a := _new_sim(t)
		a.serve(0)
		a.vel = Vector2(40, -150)
		for k in 240:
			_drive(a, k)
			a.step()
			_after_goal(a)
		var raw: Variant = JSON.parse_string(JSON.stringify(a.pack()))
		var b := _new_sim(t)
		expect(b.unpack(raw, 7), "table %d: a packed rally unpacks after a JSON round trip" % t)
		var ok := true
		for k in 240:
			_drive(a, 240 + k)
			_drive(b, 240 + k)
			a.step()
			b.step()
			_after_goal(a)
			_after_goal(b)
			if a.puck.distance_to(b.puck) > 0.01 or a.served != b.served or a.goals != b.goals:
				ok = false
		var mallet_gap := maxf(a.mallet[0].distance_to(b.mallet[0]), a.mallet[1].distance_to(b.mallet[1]))
		expect(ok and mallet_gap <= 0.01 and a.ticks == b.ticks, "table %d: the unpacked rally continues identically (mallet gap %.4f)" % [t, mallet_gap])


func _packed(p: Variant, goals: Variant) -> Variant:
	return {"goals": goals, "served": 0, "ticks": 10, "p": p}


func test_unpack_refuses_garbage() -> void:
	var sim := _new_sim(0)
	sim.goals = [1, 2]
	var before: Dictionary = sim.pack()
	var p := [50.0, 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0]
	var cases: Array = [
		null, [], "text", 7,
		{}, {"goals": [0, 0]},
		{"p": 5, "goals": [0, 0]},
		_packed(p.slice(0, 7), [0, 0]),
		_packed(p + [1.0], [0, 0]),
		_packed([NAN, 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0], [0, 0]),
		_packed([INF, 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0], [0, 0]),
		_packed(["a", 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0], [0, 0]),
		_packed([1.0e9, 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0], [0, 0]),
		_packed([null, 109.0, 0.0, 0.0, 50.0, 134.0, 50.0, 16.0], [0, 0]),
		{"p": p, "ticks": 10},
		_packed(p, [0, 0, 0]),
		_packed(p, [9, 0]),
		_packed(p, [-1, 0]),
		_packed(p, [0.5, 0]),
		_packed(p, ["1", 0]),
		_packed(p, [7, 7]),
		_packed(p, 5),
	]
	var accepted := 0
	for raw in cases:
		if sim.unpack(raw, 7):
			accepted += 1
	expect(accepted == 0, "unpack refuses all %d kinds of garbage (%d accepted)" % [cases.size(), accepted])
	expect(sim.pack() == before, "a refused unpack leaves the sim unchanged")
	expect(sim.unpack(_packed(p, [1, 2]), 7) and sim.goals == [1, 2], "a clean packed rally is accepted")
