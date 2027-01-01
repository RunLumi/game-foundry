extends "res://tests/test_guide.gd"
## Part 2 of the guide check: the depths of the classic starts. Helpers come from test_guide.gd.


func _initialize() -> void:
	_check_depths()
	print("test_guide_b.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_depths() -> void:
	var starts: Array = FALLBACK_STARTS
	var depths: Array = FALLBACK_DEPTHS
	var source := "scripts/level_factory.gd first 12"
	if ResourceLoader.exists(CLASSICS_PATH):
		var constants: Dictionary = (load(CLASSICS_PATH) as GDScript).get_script_constant_map()
		starts = constants["STARTS"]
		depths = constants["DEPTHS"]
		source = "scripts/classics.gd"
		_check(starts.size() == 180 and depths.size() == 180, "classics.gd must hold 180 starts and depths")
	print("3x3 depth check source: %s (%d boards)" % [source, starts.size()])
	var goal := _rows_goal(3)
	for i in range(starts.size()):
		var slides := _slides_to_finish(3, starts[i], goal)
		_check(slides == int(depths[i]), "3x3 board %d: %d slides, shortest %d" % [i, slides, int(depths[i])])
