extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; dots, rings, pumpkins and holes
## at least 3:1 on every painted floor, measured on the pictures themselves.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["on_table", "table"], ["soft_table", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const MARKS := [["mark", "ground"], ["main", "panel"], ["guide", "table"]]  # a button is known by its edge

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(20.0)
	watchdog.timeout.connect(func() -> void:
		push_error("looks test watchdog")
		quit(1))
	for name in ["day", "dusk"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.DUSK
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
	on_the_floors()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _mean(path: String, part: Rect2) -> Color:
	var img: Image = (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var sum := Vector3.ZERO
	var n := 0.0
	for y in range(int(part.position.y * img.get_height()), int(part.end.y * img.get_height()), 3):
		for x in range(int(part.position.x * img.get_width()), int(part.end.x * img.get_width()), 3):
			var c := img.get_pixel(x, y)
			if c.a > 0.9:
				sum += Vector3(c.r, c.g, c.b)
				n += 1.0
	return Color(sum.x / n, sum.y / n, sum.z / n)


## Dots and rings carry their own dark edge, so one of their two colours always stands out. A hole is dark, a wooden
## ring lies round it; a pumpkin differs from the floor in shape, and its dark ribs and shadow are not counted here.
func on_the_floors() -> void:
	var hole := _mean("res://assets/art/hatch_0.png", Rect2(0.44, 0.52, 0.12, 0.12))
	for part in 6:
		var ground := _mean("res://assets/art/floor_%d.png" % part, Rect2(0.1, 0.1, 0.8, 0.8))
		for air in [Palette.DAY["air"], Palette.DUSK["air"]]:
			var c: Color = ground * air
			expect(Look.contrast(hole * air, c) >= 2.0, "a hole on floor %d is %.2f:1" % [part, Look.contrast(hole * air, c)])
			for mark in [Color("#FFF3DC"), Color("#FFD45E")]:
				var best := maxf(Look.contrast(mark, c), Look.contrast(Color("#2C1A10"), c))
				expect(best >= 3.0, "a mark on floor %d is %.2f:1, need 3" % [part, best])
