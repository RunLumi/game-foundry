extends SceneTree
## How long a cut takes and why tries are thrown away. godot --headless --path . --script res://tools/measure_cuts.gd
const Cut = preload("res://scripts/cut.gd")


func _init() -> void:
	var all: Array = Cut.Figures.OUTLINES.keys()
	for size_name in Cut.ORDER:
		Cut.why = {}
		var worst := 0
		var sum := 0
		for s in 24:
			var t := Time.get_ticks_msec()
			var c := Cut.make(size_name, range(6).map(func(i: int) -> String: return all[(s * 5 + i) % all.size()]), s)
			t = Time.get_ticks_msec() - t
			worst = maxi(worst, t)
			sum += t
			if c.is_empty():
				print("NONE ", size_name, s)
		print(size_name, " mean ", sum / 24, " ms, worst ", worst, " ms, thrown away ", Cut.why)
	quit()
