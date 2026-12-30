extends SceneTree
## Checks that a range of boards can be cleared, with the solver call the generator promises.
## Usage: godot --headless --script res://tools/check_boards.gd -- <first> <last>
## Board numbers, inclusive: 1..12000 are all boards, 9001..11999 the boards of the day.
## Exit code 1 if any board in the range is not clearable.

const R = preload("res://scripts/rules.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var first := maxi(1, int(args[0]) if args.size() > 0 else 1)
	var last := mini(R.MAX_BOARD, int(args[1]) if args.size() > 1 else R.MAX_BOARD)
	var bad: Array = []
	for board in range(first, last + 1):
		if not R.solve(R.deal(board)["cells"], R.WITNESS_ADDS, "top")["ok"]:
			bad.append(board)
	print("boards %d..%d: %d checked, not clearable: %s" % [first, last, last - first + 1, bad])
	quit(0 if bad.is_empty() else 1)
