extends SceneTree
## The birds (scripts/brain.gd), played bird against bird with tools/measure.gd: games on seven tables end
## within 900 simulated seconds with no puck through a side rail and no long quiet spell; the near-goal share
## of a middle bird is higher against the first six tables than against the last six; the bird never reads
## the view, the finger or Input (comments aside); its mallet never moves more than its legs * 1.25 * pace + 1
## units a second; and for REST steps after it is served it only strolls home. Prints checks=N failures=M; exits 1
## on any failure.

const Sim = preload("res://scripts/sim.gd")
const Brain = preload("res://scripts/brain.gd")
const Pier = preload("res://scripts/pier.gd")
const Measure = preload("res://tools/measure.gd")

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
		push_error("brain test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	test_source_reads_no_view()
	test_speed_cap()
	test_rest_after_serve()
	test_games_end_well()
	test_near_share_falls_with_skill()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Comments are the bird's own words, not code: the check reads the code only.
func test_source_reads_no_view() -> void:
	var code := ""
	for line in FileAccess.get_file_as_string("res://scripts/brain.gd").split("\n"):
		code += (line.split("#")[0] as String) + "\n"
	expect(code.length() > 500, "the bird's source was read (%d characters)" % code.length())
	expect(not code.contains("view"), "the bird never reads the view")
	expect(not code.contains("at["), "the bird never reads a finger's place (at[...])")
	expect(not code.contains("Input"), "the bird never reads Input")


## Over any second, the mallet travels no more than its legs * 1.25 * pace + 1 units.
func test_speed_cap() -> void:
	var worst := -INF
	var windows := 0
	for t in [3, 15]:
		var sim := Sim.new()
		sim.setup(Pier.layout(t), 170.0)
		var bird := Brain.new()
		bird.setup(0, Pier.skill(t), 9)
		var other := Brain.new()
		other.setup(1, Pier.skill(20), 10)
		var cap := float(Pier.skill(t)["legs"]) * 1.25 * (sim.top_speed / 170.0) + 1.0
		var steps: Array = []  # the distance covered in each of the last 120 steps
		var last: Vector2 = sim.mallet[0]
		for _k in 3600:
			bird.think(sim)
			other.think(sim)
			sim.step()
			for e in sim.events:
				if e[0] == "goal0":
					sim.serve(1)
				elif e[0] == "goal1":
					sim.serve(0)
			var now: Vector2 = sim.mallet[0]
			steps.append(now.distance_to(last))
			last = now
			if steps.size() > 120:
				steps.pop_front()
			if steps.size() == 120:
				var sum := 0.0
				for d in steps:
					sum += d
				windows += 1
				worst = maxf(worst, sum - cap)
	expect(windows > 0, "the speed was measured over %d seconds" % windows)
	expect(worst <= 0.0001, "the bird's mallet never moves more than legs * 1.25 * pace + 1 in a second (worst over by %.3f)" % worst)


## After it is served, the bird strolls home for REST steps and leaves the puck alone.
func test_rest_after_serve() -> void:
	var worst := 0.0
	var expect_still := true
	var served_times := 0
	for t in [5, 15, 25]:
		var sim := Sim.new()
		sim.setup(Pier.layout(t), 170.0)
		var bird := Brain.new()
		bird.setup(0, Pier.skill(t), 21)
		var other := Brain.new()
		other.setup(1, Pier.skill(t), 22)
		var since := 0
		var anchor: Vector2 = sim.mallet[0]
		var was_served := false
		for _k in 12000:
			bird.think(sim)
			other.think(sim)
			sim.step()
			for e in sim.events:
				if e[0] == "goal0":
					sim.serve(1)
				elif e[0] == "goal1":
					sim.serve(0)
			var served_now: bool = sim.served == 0
			if served_now and not was_served:
				served_times += 1
				since = 0
				anchor = sim.mallet[0]
			was_served = served_now
			if served_now and since < Brain.REST:
				since += 1
				worst = maxf(worst, sim.mallet[0].distance_to(anchor))
				anchor = sim.mallet[0]
				expect_still = expect_still and sim.puck.y == Sim.H / 2.0 + Sim.SERVE_AT
	expect(served_times > 0, "the bird was served %d times" % served_times)
	expect(worst <= 214.0 * 0.4 * Sim.STEP, "the bird only strolls while it rests (%.2f units a step)" % worst)
	expect(expect_still, "the bird leaves the served puck alone while it rests")


## Seven tables, four games each, a table's own bird on both sides, to three goals: each game ends within 900 s, no puck gets through a side
## rail, and no spell without a hit reaches 20 s.
func test_games_end_well() -> void:
	var unfinished := 0
	var bad_games := 0
	var longest_quiet := 0.0
	var games := 0
	for t in [0, 5, 9, 14, 19, 24, 29]:
		for seed_no in range(1, 5):
			var r: Dictionary = Measure.play(t, seed_no, Pier.skill(t), Pier.skill(t), 170.0, 3, 900)
			games += 1
			if maxi(int(r["near"]), int(r["far"])) < 3:
				unfinished += 1
			if int(r["bad"]) > 0:
				bad_games += 1
			longest_quiet = maxf(longest_quiet, float(r["quiet"]))
	expect(games == 28, "all 28 games were played (%d)" % games)
	expect(unfinished == 0, "every game ends within 900 simulated seconds (%d unfinished)" % unfinished)
	expect(bad_games == 0, "no puck gets through a side rail in any game (%d games)" % bad_games)
	expect(longest_quiet < 20.0, "no spell without a hit reaches 20 s (longest %.1f s)" % longest_quiet)


## A middle bird scores a larger share of the goals against the early birds than the late ones.
func test_near_share_falls_with_skill() -> void:
	var easy := _share(range(0, 6))
	var hard := _share(range(24, 30))
	expect(easy > hard, "the near-goal share is higher against tables 0..5 (%.2f) than 24..29 (%.2f)" % [easy, hard])


func _share(tables: Array) -> float:
	var near := 0
	var far := 0
	for t in tables:
		for seed_no in [1, 2]:
			var r: Dictionary = Measure.play(int(t), seed_no, Pier.skill(15), Pier.skill(int(t)), 170.0)
			near += int(r["near"])
			far += int(r["far"])
	return float(near) / maxf(1.0, float(near + far))
