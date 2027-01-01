extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface; suits at least 5.5:1 on the cards; marks and rings at least 3:1.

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
	for look in [Palette.DAY, Palette.NIGHT]:
		expect(maxf(Look.contrast(look["panel"], look["rug"]), Look.contrast(look["ink"], look["rug"])) >= 3.0, "a name plate or its edge stands out from the rug")
	for tint in Palette.TWO + Palette.FOUR:
		expect(Look.contrast(tint, Palette.CARD) >= 5.5, "every suit is readable on a card (%.2f)" % Look.contrast(tint, Palette.CARD))
	for name in ["rug", "main"]:
		expect(Look.contrast(Palette.DAY[name], Palette.CARD) >= 5.5, "the number on a ticket: %s" % name)
	expect(Look.contrast(Palette.GOLD, Palette.DAY["rug"]) >= 3.0 and Look.contrast(Palette.GOLD, Palette.NIGHT["rug"]) >= 3.0, "the gold ring on the rug")
	expect(Palette.FOUR[0] != Palette.FOUR[3] and Palette.FOUR[1] != Palette.FOUR[2], "four suits, four colours")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
