extends SceneTree
## Vine and milestone checks: pure layout inside the rect, determinism, milestone marks, and
## odd input (empty, 500 results, values 0 to 3).
const Vine = preload("res://scripts/vine.gd")
const Milestones = preload("res://scripts/milestones.gd")

const SIZES := [Vector2(190, 64), Vector2(330, 120), Vector2(120, 60)]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_milestones()
	_check_layout()
	_check_determinism()
	_check_odd_input()
	print("test_vine checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_milestones() -> void:
	expect(Milestones.reached(0, 1) == 1, "first game reaches mark 1")
	expect(Milestones.reached(9, 10) == 10, "tenth game reaches mark 10")
	expect(Milestones.reached(24, 25) == 25, "25th game reaches mark 25")
	expect(Milestones.reached(10, 10) == 0, "no step means no mark")
	expect(Milestones.reached(0, 300) == 250, "a big jump reports the largest mark passed")
	expect(Milestones.earned(0).is_empty(), "no earned marks at zero games")
	expect(Milestones.earned(12) == [1, 10], "twelve games earn marks 1 and 10")
	expect(Milestones.birds(0) == 0, "zero games, zero birds")
	expect(Milestones.birds(12) == 2, "twelve games, two birds")
	expect(Milestones.birds(250) == 6, "250 games, six birds")
	expect(Milestones.birds(100000) == 6, "birds are capped by the marks")


func _check_layout() -> void:
	for sz in SIZES:
		var rect := Rect2(Vector2.ZERO, sz)
		var fit: int = Vine.fit_count(sz)
		expect(fit >= 6 and fit <= 40, "fit is within 6 to 40 for %s" % str(sz))
		for n in range(0, 61):
			var pts: Array = Vine.layout_points(sz, n)
			expect(pts.size() == mini(n, fit), "point count for n=%d at %s" % [n, str(sz)])
			for i in pts.size():
				var p: Vector2 = pts[i]
				expect(rect.has_point(p), "point %d inside %s for n=%d" % [i, str(sz), n])
				if i > 0:
					expect(p.x > (pts[i - 1] as Vector2).x, "points run left to right at %s" % str(sz))


func _check_determinism() -> void:
	var a: Array = Vine.layout_points(Vector2(330, 120), 20)
	var b: Array = Vine.layout_points(Vector2(330, 120), 20)
	expect(a == b, "layout is deterministic")
	expect(Vine.fit_count(Vector2(190, 64)) == Vine.fit_count(Vector2(190, 64)), "fit is deterministic")


func _check_odd_input() -> void:
	var v: Vine = Vine.new()
	v.size = Vector2(190, 64)
	v.setup([], 0, false, "empty")
	expect(v.shown_count() == 0, "empty results show nothing")
	v.setup([0, 1, 2, 3], 0, false, "values 0 to 3")
	expect(v.shown_count() == 4, "four small results all fit")
	var big: Array = []
	for i in 500:
		big.append(i % 4)
	v.setup(big, 300, false, "500 results")
	expect(v.shown_count() == Vine.fit_count(v.size), "500 results show only what fits")
	expect(v.shown_count() <= 40, "never more than 40 leaves")
	v.setup(big, 0, true, "500 results, animated")
	expect(v.shown_count() == Vine.fit_count(v.size), "animated setup outside the tree is safe")
	v.free()
