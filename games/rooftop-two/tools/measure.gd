extends SceneTree
## How the players do against each other, and how long they think.
## Usage: Godot --headless --path games/rooftop-two --script res://tools/measure.gd -- <first seed> <hands> <tries of seat 0> <tries of the others> [hk|manila]
## Tries 0: as the easy players; -1: always the weakest card that is enough.

const Deal = preload("res://scripts/deal.gd")
const Brain = preload("res://scripts/brain.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var won := [0, 0, 0, 0]
	var lost := [0, 0, 0, 0]
	var moves := 0
	var slowest := 0
	var spent := 0
	var step_most := 0
	var rules: String = a[4] if a.size() > 4 else "hk"
	for n in a[1].to_int():
		var g = Deal.deal(a[0].to_int() + n, rules)
		while not g.is_over():
			var tries: int = a[2].to_int() if g.turn == 0 else a[3].to_int()
			if tries < 0:
				var can: Array = g.options()
				if can.is_empty() or not g.play(can[0]):
					g.pass_by()
				continue
			var b := Brain.new()
			var t := Time.get_ticks_usec()
			b.begin(Brain.look(g, g.turn), tries, hash([g.seed_value, g.plays.size()]))
			while not b.is_done():
				var t2 := Time.get_ticks_usec()
				b.step()
				step_most = maxi(step_most, Time.get_ticks_usec() - t2)
			t = Time.get_ticks_usec() - t
			spent += t
			slowest = maxi(slowest, t)
			moves += 1
			var does: Array = b.best()[0]
			if does.is_empty():
				g.pass_by()
			else:
				g.play(does)
		won[g.winner] += 1
		for s in 4:
			lost[s] += g.points()[s]
	print("won %s, points each hand %s; %d moves, %.1f ms on average, %.1f at most, longest step %.1f" % [str(won), str(lost.map(func(x: int) -> float: return snappedf(float(x) / a[1].to_int(), 0.1))), moves, spent / 1000.0 / maxi(1, moves), slowest / 1000.0, step_most / 1000.0])
	quit()
