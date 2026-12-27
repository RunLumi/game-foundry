extends SceneTree
## Proves which numbered deals can be won (the claim behind scripts/deals.gd). A deal is offered
## when the search that gives the hints finds a win from its start, within the limits it has on a
## phone; the winning moves are then played through with the table's rules, one by one.
##   godot --headless --path . --script tools/prove_deals.gd -- 1 1250
## Run ranges side by side. Prints a line for each deal to leave out.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")


static func plays_to_a_win(start: Dictionary, line: Array) -> bool:
	var st := R.settle_all(start)
	for m in line:
		if not R.can_move(st, m):
			return false
		st = R.settle_all(R.apply(st, m))
	return R.won(st)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var won := 0
	for n in range(int(a[0]), int(a[1]) + 1):
		var line := Solver.solve(R.deal(n), Solver.TRY_LIMIT, true)
		if not line.is_empty() and plays_to_a_win(R.deal(n), line):
			won += 1
		else:
			print("deal %d: %s" % [n, "leave out" if line.is_empty() else "BROKEN LINE"])
	print("deals %s to %s: %d won" % [a[0], a[1], won])
	quit()
