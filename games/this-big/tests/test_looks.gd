extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; pips at least 7:1 on the dice; marks and rings at least 3:1 against what they sit on.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const MARKS := [["mark", "table"], ["mark", "ground"], ["mark", "panel"], ["main", "panel"], ["soft", "panel"], ["fish", "panel"], ["fish", "table"], ["ink", "sea"]]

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
	expect(Look.contrast(Palette.PIP, Palette.DIE) >= 7.0, "pips on a die")
	expect(Look.contrast(Palette.PIP, Palette.ENAMEL) >= 7.0, "the number on a mug")
	expect(Look.contrast(Palette.DAY["fish"], Palette.DIE) >= 3.0, "the ring and the wild fish on a die")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
