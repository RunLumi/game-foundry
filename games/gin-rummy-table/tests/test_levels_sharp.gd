extends "res://tests/test_levels.gd"
## Sharp against Steady: closer, so more deals.


func _init() -> void:
	strong = AI.SHARP
	weak = AI.STEADY
	deals = 600
	least = 1.0
