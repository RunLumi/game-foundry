extends SceneTree
## Puffin Pier colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface
## (ink and soft on ground and panel, on_leaf on leaf). Marks are at least 3:1 against what they sit on:
## the leaf, chalk, puck and post marks on the table and the near strip, the lit lamp on the rail, soft
## on the panel, leaf on the ground, the bird's coat on the table and the near strip, and the unlit lamp
## on the rail. Prints checks=N failures=M; exits 1 on any failure.

const Palette = preload("res://scripts/palette.gd")
const Bird = preload("res://scripts/bird.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["soft", "ground"], ["soft", "panel"], ["on_leaf", "leaf"]]
const MARKS := [["ring", "table"], ["ring", "near"], ["chalk", "table"], ["chalk", "near"], ["puck", "table"],
	["puck", "near"], ["post", "table"], ["post", "near"], ["lamp_on", "rail"], ["soft", "panel"], ["leaf", "ground"],
	["lamp_off", "rail"]]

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
		for surface in ["table", "near"]:
			var coat := Look.contrast(Bird.COAT, pal[surface])
			expect(coat >= 3.0, "%s: the bird's coat on %s is %.2f:1, need 3" % [name, surface, coat])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
