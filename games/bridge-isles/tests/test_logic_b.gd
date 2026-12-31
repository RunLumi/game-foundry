extends "res://tests/test_logic.gd"
## The second half of the logic sweep: boards 476 to 950 (see test_logic.gd).


func run() -> void:
	for index in range(476, Boards.COUNT + Boards.DAY_COUNT):
		_board(index)
	print("  reasons used on the boards 476 to 950: %s" % str(seen))
