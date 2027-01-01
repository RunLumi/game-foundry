extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface. What the player must be
## able to see to play is at least 3:1 against what it lies on: a lit window against a dark one and against the wall,
## a shuttered window against the wall, the hint's frame and the flower pot wherever they can lie, the moon on its
## sky, the drawn buttons. Both looks have the same tokens. Prints checks=N failures=M.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"], ["on_sign", "sign"]]
## Single marks: [what, on what].
const MARKS := [["lit", "dark"], ["lit", "frame"], ["lit", "wall"], ["ink", "panel"], ["ink", "ground"], ["main", "ground"], ["main", "panel"],
	["pot", "frame"], ["bloom", "frame"], ["ring", "frame"], ["moon", "sky_top"], ["on_sign", "sign"]]
## Marks drawn with an outline: one of the two colours must stand out from each ground. [name, colours, grounds].
const OUTLINED := [
	["a shuttered window", ["frame", "dark", "sill"], ["wall"]],
	["the hint's frame", ["ring", "frame"], ["wall", "lit", "dark"]],
	["the flower pot's bloom", ["bloom", "frame"], ["wall", "lit", "dark", "sill"]],
	["the street sign", ["sign", "on_sign"], ["sky_top", "sky_low"]],
]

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
	expect(Palette.LOOKS == ["auto", "day", "dusk"], "three looks: automatic, early evening, midnight")
	expect(Palette.tokens("day") == Palette.DAY and Palette.tokens("dusk") == Palette.DUSK, "each look has its colours")
	expect(Palette.tokens("auto") in [Palette.DAY, Palette.DUSK] and Palette.tokens("nonsense") == Palette.DAY, "automatic is one of the two; anything else is early evening")
	var day_keys: Array = Palette.DAY.keys()
	var dusk_keys: Array = Palette.DUSK.keys()
	day_keys.sort()
	dusk_keys.sort()
	expect(day_keys == dusk_keys, "both looks have the same tokens")
	var used := RegEx.create_from_string("pal\\[\"([a-z_]+)\"\\]")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for m in used.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				expect(Palette.DAY.has(m.get_string(1)) and Palette.DUSK.has(m.get_string(1)), "%s uses the colour \"%s\", which both looks have" % [file, m.get_string(1)])
	for name in ["day", "dusk"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.DUSK
		for key in pal:
			expect(pal[key] is Color, "%s: %s is a colour" % [name, key])
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
		for row in OUTLINED:
			for ground in row[2]:
				var best := 0.0
				for colour in row[1]:
					if colour != ground:
						best = maxf(best, Look.contrast(pal[colour], pal[ground]))
				expect(best >= 3.0, "%s: %s on %s is %.2f:1 at best (%s), need 3" % [name, row[0], ground, best, ", ".join(row[1])])
		# The moon stands in the upper part of the sky, which runs from sky_top down to sky_low (house_view.gd).
		for part in [0.0, 0.1, 0.2]:
			var sky: Color = pal["sky_top"].lerp(pal["sky_low"], part)
			expect(Look.contrast(pal["moon"], sky) >= 3.0, "%s: the moon on the sky %d%% of the way down is %.2f:1, need 3" % [name, int(part * 100), Look.contrast(pal["moon"], sky)])
		expect(pal["lit"] != pal["dark"] and pal["ground"].a == 1.0 and pal["panel"].a == 1.0, "%s: surfaces under text are solid" % name)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
