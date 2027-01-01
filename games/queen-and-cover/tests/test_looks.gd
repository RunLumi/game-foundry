extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; marks, rings and the aiming line at least 3:1.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"], ["main", "ground"]]
const MARKS := [["mark", "ground"], ["main", "panel"], ["soft", "panel"], ["guide", "ground"]]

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
	for pair in [[Palette.CREAM, Palette.CREAM_RING], [Palette.BLACK, Palette.BLACK_RING], [Palette.QUEEN, Palette.QUEEN_RING], [Palette.STRIKER, Palette.STRIKER_RING], [Palette.LINE, Palette.WOOD], [Palette.LINE, Color.WHITE], [Palette.BLACK, Palette.WOOD], [Palette.QUEEN, Palette.WOOD]]:
		expect(Look.contrast(pair[0], pair[1]) >= 3.0, "a mark on the board stands out (%s on %s, %.2f)" % [str(pair[0]), str(pair[1]), Look.contrast(pair[0], pair[1])])
	expect(Look.contrast(Palette.CREAM, Palette.BLACK) >= 7.0, "the two colours of pieces are far apart")
	expect(Look.contrast(Palette.CREAM.darkened(0.30), Palette.CREAM) >= 1.8, "a cream piece has a darker rim")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
