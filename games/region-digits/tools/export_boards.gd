extends SceneTree
# Writes the shipped boards (data/boards.json). Each board comes from a fixed seed, so the file can be
# rebuilt exactly, and every board is checked again with the solver before it is written.
#
# Usage (from the repository root):
#   godot --headless --path games/region-digits --script res://tools/export_boards.gd -- /absolute/path/boards.json
#
# Board sizes and counts: 5x5 and 6x6 only. Boards above 6x6 are too slow to generate in tests
# (7x7 averaged 39 s per board; see README.md).

const Generator := preload("res://scripts/suguru/generator.gd")
const Solver := preload("res://scripts/suguru/solver.gd")

# size, clues kept, boards wanted, first seed
const PLAN := [
	{"w": 5, "h": 5, "clues": 11, "count": 12, "seed": 5001},
	{"w": 6, "h": 6, "clues": 14, "count": 12, "seed": 6001},
]
const MAX_TRIES_PER_BOARD := 40


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -- /absolute/path/boards.json")
		quit(2)
		return
	var boards: Array = []
	for plan in PLAN:
		boards.append_array(_boards_for(plan))
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		printerr("cannot write " + args[0])
		quit(1)
		return
	file.store_string(JSON.stringify({"version": 1, "boards": boards}, "  ") + "\n")
	file.close()
	print("wrote %d boards to %s" % [boards.size(), args[0]])
	quit(0)


func _boards_for(plan: Dictionary) -> Array:
	var out: Array = []
	var seed_value: int = plan["seed"]
	var tries := 0
	while out.size() < int(plan["count"]) and tries < int(plan["count"]) * MAX_TRIES_PER_BOARD:
		tries += 1
		var puzzle := Generator.generate(int(plan["w"]), int(plan["h"]), seed_value, int(plan["clues"]))
		seed_value += 1
		if puzzle.is_empty():
			continue
		if int(Solver.count_solutions(puzzle, 2)["count"]) != 1:
			continue
		out.append({
			"id": "%dx%d-%02d" % [int(plan["w"]), int(plan["h"]), out.size() + 1],
			"w": int(plan["w"]),
			"h": int(plan["h"]),
			"regions": puzzle["regions"],
			"givens": puzzle["givens"],
			"solution": puzzle["solution"],
		})
	return out
