extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; the light, mirrors and glass at least 3:1 on every floor.

const Palette = preload("res://scripts/palette.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["ink", "table"], ["soft", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const MARKS := [["mark", "table"], ["mark", "ground"], ["main", "panel"], ["main", "table"], ["ink", "wall"]]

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
	for night in [false, true]:
		var pal: Dictionary = Palette.DUSK if night else Palette.DAY
		for part in Palette.FLOORS.size():
			for odd in [false, true]:
				var c := Palette.floor_of(part, odd, night)
				expect(Look.contrast(pal["beam"], c) >= 3.0, "the light on floor %d is %.2f:1, need 3" % [part, Look.contrast(pal["beam"], c)])
				for thing in [Art.SILVER, Art.BRASS, Color("#BFF0FF"), Color("#C4C9D8")]:
					expect(Look.contrast(thing, c) >= 3.0, "a mirror or glass on floor %d is %.2f:1, need 3" % [part, Look.contrast(thing, c)])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
