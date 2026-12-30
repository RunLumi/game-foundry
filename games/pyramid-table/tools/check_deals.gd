extends SceneTree
## Tries solver.gd on a range of deals and writes [[deal, answer, positions], ...] as JSON
## (answer: 0 not known, 1 can be won, 2 proved impossible). Every winning line is played back
## with rules.gd. Ranges are independent: run several at once, then tools/build_deals.py.
##   godot --headless --script res://tools/check_deals.gd -- <first> <last> <out.json>

const Solver = preload("res://scripts/solver.gd")
const R = preload("res://scripts/rules.gd")
const LIMIT := 12000


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var rows: Array = []
	var bad := 0
	for n in range(int(args[0]), int(args[1]) + 1):
		var solver := Solver.new()
		solver.begin(R.deal(n))
		var answer := solver.search(LIMIT)
		if answer == Solver.WON and not _plays(n, solver.line()):
			bad += 1
		rows.append([n, answer, solver.total])
	var f := FileAccess.open(args[2], FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print("deals %s-%s: %d lines that do not win" % [args[0], args[1], bad])
	quit(1 if bad > 0 else 0)


func _plays(n: int, line: Array) -> bool:
	var st := R.deal(n)
	for m in line:
		if not R.can_move(st, m):
			return false
		st = R.apply(st, m)
	return R.won(st)
