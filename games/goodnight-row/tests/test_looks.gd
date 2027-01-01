extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface. What the player must be
## able to see to play is at least 3:1 against what it lies on: a lit window against a dark one and against the wall,
## a shuttered window against the wall, the hint's frame and the flower pot wherever they can lie, the moon on its
## sky, the drawn buttons. Both looks have the same tokens. Prints checks=N failures=M.

const Palette = preload("res://scripts/palette.gd")
const Houses = preload("res://scripts/houses.gd")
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

## What every street sets for itself (Palette.of_street).
const STREET_KEYS := ["band", "door", "roof", "roof_line", "wall", "wall_line"]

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
				expect((Palette.DAY.has(m.get_string(1)) and Palette.DUSK.has(m.get_string(1))) or (file == "facade.gd" and m.get_string(1) in STREET_KEYS), "%s uses the colour \"%s\", which both looks have" % [file, m.get_string(1)])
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
		_streets(name, pal)
		expect(pal["lit"] != pal["dark"] and pal["ground"].a == 1.0 and pal["panel"].a == 1.0, "%s: surfaces under text are solid" % name)
	expect(Palette.DAY_STREETS.size() == Houses.STREETS.size() and Palette.DUSK_STREETS.size() == Houses.STREETS.size(), "every street has its colours in both looks")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Every wall of every street: the same six colours each, a lit window, a closed one, the hint's frame and the pot
## stand out from it, and no two streets share a wall or a roof style's colours.
func _streets(name: String, pal: Dictionary) -> void:
	var walls := {}
	for s in Houses.STREETS.size():
		for k in 4:
			var mine := Palette.of_street(pal, s, k)
			for key in STREET_KEYS:
				expect(mine.get(key) is Color and (mine[key] as Color).a == 1.0, "%s, street %d: %s is a solid colour" % [name, s, key])
			expect(mine["ink"] == pal["ink"] and mine["lit"] == pal["lit"], "%s, street %d: everything else is the look's own" % [name, s])
			var wall: Color = mine["wall"]
			expect(not walls.has(wall) or int(walls[wall]) == s, "%s: streets %d and %d have walls of their own" % [name, s, int(walls.get(wall, s))])
			walls[wall] = s
			expect(Look.contrast(pal["lit"], wall) >= 3.0, "%s, street %d/%d: a lit window on the wall is %.2f:1, need 3" % [name, s, k, Look.contrast(pal["lit"], wall)])
			for row in OUTLINED:
				if not "wall" in row[2]:
					continue
				var best := 0.0
				for colour in row[1]:
					best = maxf(best, Look.contrast(pal[colour], wall))
				expect(best >= 3.0, "%s, street %d/%d: %s on the wall is %.2f:1 at best, need 3" % [name, s, k, row[0], best])
			expect(Look.contrast(mine["door"], pal["sill"]) >= 3.0, "%s, street %d/%d: the number on the door is %.2f:1, need 3" % [name, s, k, Look.contrast(mine["door"], pal["sill"])])
