extends SceneTree
## Every cut is a real jigsaw: whole pieces, no gap, no overlap, every figure there, the same seed the
## same cut. 40 seeds of each size for every picture's figures.

const Cut = preload("res://scripts/cut.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


func _init() -> void:
	var sets: Array = preload("res://scripts/gallery.gd").PICTURES.map(func(p: Dictionary) -> Array: return p["shapes"])
	var slowest := 0
	var smallest := INF
	for size_name in Cut.ORDER:
		for s in 40:
			var figures: Array = sets[s % sets.size()]
			var t0 := Time.get_ticks_msec()
			var cut := Cut.make(size_name, figures, s * 7919 + 13)
			slowest = maxi(slowest, Time.get_ticks_msec() - t0)
			var name_ := "%s seed %d" % [size_name, s]
			expect(not cut.is_empty(), name_ + " can be cut")
			if cut.is_empty():
				continue
			var pieces: Array = cut["pieces"]
			expect(pieces.size() == Cut.count(size_name), name_ + " has its number of pieces")
			var total := 0.0
			for i in pieces.size():
				var p: Dictionary = pieces[i]
				total += Cut.area(p["poly"])
				smallest = minf(smallest, Cut.area(p["poly"]) / (cut["cell"].x * cut["cell"].y))
				expect(not Geometry2D.triangulate_polygon(p["poly"]).is_empty(), "%s piece %d can be drawn" % [name_, i])
				expect(Rect2(-0.1, -0.1, Cut.W + 0.2, Cut.H + 0.2).encloses(p["box"]), "%s piece %d lies on the board" % [name_, i])
				for k in range(i + 1, pieces.size()):
					if not p["box"].intersects(pieces[k]["box"]):
						continue
					var over := 0.0
					for o in Geometry2D.intersect_polygons(p["poly"], pieces[k]["poly"]):
						over += Cut.area(o)
					expect(over < 0.5, "%s pieces %d and %d overlap by %.2f" % [name_, i, k, over])
			expect(absf(total - Cut.W * Cut.H) < 6.0, name_ + " covers the board")
			expect(pieces.filter(func(p: Dictionary) -> bool: return p["figure"] != "").size() == Cut.SIZES[size_name][2], name_ + " has its figures")
	var one := Cut.make("large", sets[0], 5)
	expect(str(one) == str(Cut.make("large", sets[0], 5)), "the same seed gives the same cut")
	expect(str(one) != str(Cut.make("large", sets[0], 6)), "another seed gives another cut")
	print("slowest cut %d ms, smallest piece %.2f of a cell" % [slowest, smallest])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
