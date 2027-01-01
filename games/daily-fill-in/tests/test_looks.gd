extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text and the letters of the page are at least 4.5:1 on their
## surface, marks 3:1.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["on_table", "table"], ["soft_table", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const BOARD := [["letter", "square"], ["printed", "square"], ["on_marker", "marker"], ["on_marker", "glow"]]
const MARKS := [["ring", "square"], ["main", "panel"], ["line", "square"], ["marker", "black"]]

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
		for pair in TEXT + BOARD:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		var casing: String = "black" if name == "night" else "square"  # drawn under the ring, see page_view.gd
		expect(Look.contrast(pal["ring"], pal[casing]) >= 4.5, "%s: the hint ring on its casing" % name)
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
