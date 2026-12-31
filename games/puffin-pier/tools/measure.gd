extends SceneTree
## Plays every table without a screen and prints how a fixed player fares on it.
## Godot --headless --path games/puffin-pier --script res://tools/measure.gd -- [first] [last] [games] [reference table] [pace]
const Sim = preload("res://scripts/sim.gd")
const Brain = preload("res://scripts/brain.gd")
const Pier = preload("res://scripts/pier.gd")

static func play(i: int, seed_no: int, near: Dictionary, far: Dictionary, pace: float, to_win: int = 5, max_s: int = 600) -> Dictionary:
	var sim := Sim.new()
	sim.setup(Pier.layout(i), pace)
	var a := Brain.new()
	var b := Brain.new()
	a.setup(0, near, seed_no * 2 + 1)
	b.setup(1, far, seed_no * 2 + 2)
	sim.serve(seed_no % 2)
	var quiet := 0
	var longest := 0
	var bad := 0
	while maxi(sim.goals[0], sim.goals[1]) < to_win and sim.ticks < max_s * 120:
		a.think(sim)
		b.think(sim)
		sim.step()
		quiet += 1
		if not sim.puck.is_finite() or sim.puck.x < 5.4 or sim.puck.x > 94.6:
			bad += 1
		for e in sim.events:
			if e[0] == "hit0" or e[0] == "hit1":
				longest = maxi(longest, quiet)
				quiet = 0
			elif e[0] == "goal0":
				sim.serve(1)
			elif e[0] == "goal1":
				sim.serve(0)
	longest = maxi(longest, quiet)
	return {"near": sim.goals[0], "far": sim.goals[1], "s": sim.ticks / 120.0, "quiet": longest / 120.0, "bad": bad}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 0 else 0
	var last := int(a[1]) if a.size() > 1 else Pier.count() - 1
	var n := int(a[2]) if a.size() > 2 else 20
	var ref_no := int(a[3]) if a.size() > 3 else 15  # -1: the table's own bird on both sides
	var pace := float(a[4]) if a.size() > 4 else 170.0
	for i in range(first, last + 1):
		var near := 0
		var far := 0
		var wins := 0
		var secs := 0.0
		var quiet := 0.0
		var cut := 0
		var bad := 0
		for g in n:
			var r := play(i, g + 1, Pier.skill(i if ref_no < 0 else ref_no), Pier.skill(i), pace)
			near += r["near"]
			far += r["far"]
			wins += 1 if r["near"] > r["far"] else 0
			cut += 1 if maxi(r["near"], r["far"]) < 5 else 0
			secs += r["s"]
			quiet = maxf(quiet, r["quiet"])
			bad += r["bad"]
		print("table %2d  goals %3d:%3d share %.2f  wins %2d/%d  mean %.0f s  longest quiet %.1f s  unfinished %d  off %d" % [i, near, far, float(near) / maxi(1, near + far), wins, n, secs / n, quiet, cut, bad])
	quit()
