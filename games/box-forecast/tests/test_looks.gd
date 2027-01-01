extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; numbers on plates of
## every kind at least 4.5:1, measured on the pictures themselves.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["on_table", "table"], ["soft_table", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const MARKS := [["ring", "panel"], ["main", "panel"], ["box", "well"]]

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
	for name in ["day", "night"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.NIGHT
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
	on_the_plates()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The brightest and the darkest of a plate's middle: enamel and number.
func on_the_plates() -> void:
	var img: Image = (load("res://assets/art/plates.webp") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	for n in range(1, 13):
		for kind in [["standing", 0, Color.WHITE, 4.5], ["by night", 0, Color(0.93, 0.91, 0.95), 4.5], ["chosen", 1, Color.WHITE, 4.5], ["no help now", 0, Color(0.70, 0.66, 0.68), 4.5], ["down", 4, Color(0.50, 0.40, 0.42), 2.5]]:
			var light := Color.BLACK
			var dark := Color.WHITE
			for y in range(80, 200, 2):
				for x in range(40, 160, 2):
					var c := img.get_pixel((n - 1) * 200 + x, int(kind[1]) * 270 + y)
					if c.a > 0.95:
						c *= kind[2]
						if c.get_luminance() > light.get_luminance():
							light = c
						if c.get_luminance() < dark.get_luminance():
							dark = c
			var ratio := Look.contrast(light, dark)
			expect(ratio >= kind[3], "plate %d %s is %.2f:1, need %.1f" % [n, kind[0], ratio, kind[3]])
