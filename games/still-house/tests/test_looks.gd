extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface and marks at least 3:1.
## On the plan: a room's number (drawn in `ink`; on a screen in `lattice`;
## for a full room in `floor` on a disc of `ink`, which is told from a screen under it by colour or by its ring; for a room over its number in `mark`) is at least 4.5:1 on what lies behind it; the hatching of
## shut-in floor and the walls at least 3:1 on both floors; a screen is told from the floor at 3:1 by its own
## colour or by its lattice frame; the wind at 3:1 by its white streak, or by its edge with the streak 3:1 inside
## it; the player's ring has an outline that is 3:1 against the ring; on the tool switch's plate (`glow`) the
## screen and the ring of the mark tool are at least 3:1. No token of another game is left in the palette.

const Palette = preload("res://scripts/palette.gd")
const Art = preload("res://scripts/art.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["ink", "table"], ["soft", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"],
	["ink", "floor"], ["ink", "floor2"], ["lattice", "screen"], ["floor", "ink"], ["mark", "floor"], ["mark", "floor2"]]
const MARKS := [["mark", "table"], ["mark", "ground"], ["main", "panel"], ["main", "table"],
	["wall", "floor"], ["wall", "floor2"], ["screen", "glow"]]
const TOKENS := ["table", "ground", "panel", "ink", "soft", "main", "on_main", "guide", "mark", "shade", "glow",
	"floor", "floor2", "wall", "frame", "screen", "lattice", "wind", "wind_edge"]
const GONE := ["papers", "cork", "pin"]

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
	expect(Palette.DAY.keys() == Palette.DUSK.keys(), "both looks have the same tokens")
	expect(Palette.LOOKS == ["auto", "day", "dusk"], "three looks to choose from")
	for name in ["day", "dusk"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.DUSK
		expect(Palette.tokens(name) == pal, "%s: tokens() gives this look" % name)
		for token in TOKENS:
			expect(pal.has(token) and pal[token] is Color, "%s: the token %s is a colour" % [name, token])
		expect(pal.size() == TOKENS.size(), "%s: and there is no other token (%s)" % [name, str(pal.keys().filter(func(k: String) -> bool: return not k in TOKENS))])
		for token in GONE:
			expect(not pal.has(token), "%s: no %s, which belonged to another game" % [name, token])
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
		plan(name, pal)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## What is drawn on the plan with colours that are mixed or fixed in art.gd.
func plan(name: String, pal: Dictionary) -> void:
	for token in ["floor", "floor2", "screen", "lattice", "wall", "frame", "wind", "wind_edge", "ink", "mark"]:
		expect(pal[token].a == 1.0, "%s: %s is a solid colour" % [name, token])
	expect(pal["floor"] != pal["floor2"], "%s: two floors, so rooms side by side differ a little" % name)
	for floor in ["floor", "floor2"]:
		# The hatching of floor that is shut in: `mark`, nine parts in ten, over the floor.
		var hatch: Color = pal[floor].lerp(pal["mark"], 0.9)
		expect(Look.contrast(hatch, pal[floor]) >= 3.0, "%s: the lines of shut-in floor on %s are %.2f:1, need 3" % [name, floor, Look.contrast(hatch, pal[floor])])
		# A screen is told from the floor by its own colour or by the lattice frame drawn round it.
		var by_frame := Look.contrast(pal["lattice"], pal[floor])
		expect(Look.contrast(pal["screen"], pal[floor]) >= 3.0 or by_frame >= 3.0, "%s: a screen stands out from %s (%.2f:1 by colour, %.2f:1 by its frame; need 3 for one)" % [name, floor, Look.contrast(pal["screen"], pal[floor]), by_frame])
		# The wind: a white streak inside an edge. The streak is 3:1 against the floor, or the edge is and the
		# streak is 3:1 inside it.
		var edge: Color = pal[floor].lerp(pal["wind_edge"], 0.8)
		var streak := Look.contrast(pal["wind"], pal[floor])
		var inside := Look.contrast(pal["wind"], edge)
		expect(streak >= 3.0 or (Look.contrast(edge, pal[floor]) >= 3.0 and inside >= 3.0), "%s: the wind is told from %s: streak %.2f:1, or its edge %.2f:1 with the streak %.2f:1 inside it; need 3" % [name, floor, streak, Look.contrast(edge, pal[floor]), inside])
		print("%s %s: ink %.2f, mark %.2f, screen %.2f, wall %.2f, wind %.2f, wind edge %.2f" % [name, floor, Look.contrast(pal["ink"], pal[floor]), Look.contrast(pal["mark"], pal[floor]),
			Look.contrast(pal["screen"], pal[floor]), Look.contrast(pal["wall"], pal[floor]), streak, Look.contrast(edge, pal[floor])])
	# The lattice on a screen is drawn three parts in four over the panel.
	var thin: Color = pal["screen"].lerp(pal["lattice"], 0.75)
	expect(Look.contrast(thin, pal["screen"]) >= 3.0, "%s: the thin lattice lines are %.2f:1 on the screen, need 3" % [name, Look.contrast(thin, pal["screen"])])
	# A full room's disc on a square that holds a screen: told from the screen by its own colour, or by the lattice
	# ring drawn round it.
	var disc := Look.contrast(pal["ink"], pal["screen"])
	var arc := minf(Look.contrast(pal["lattice"], pal["ink"]), Look.contrast(pal["lattice"], pal["screen"]))
	expect(disc >= 3.0 or arc >= 3.0, "%s: a full room's disc on a screen is %.2f:1 against it, its ring %.2f:1 against both; need 3 for one" % [name, disc, arc])
	# The player's ring is drawn in `ink` inside an outline: black under light ink, white under dark ink, a little
	# clear. On any floor one of the two stands out; here the ring against its own outline.
	for floor in ["floor", "floor2"]:
		var outline: Color = pal[floor].lerp(Color.BLACK if pal["ink"].get_luminance() > 0.5 else Color.WHITE, 0.55)
		var ring := Look.contrast(pal["ink"], pal[floor])
		expect(ring >= 3.0 and Look.contrast(pal["ink"], outline) >= 3.0, "%s: the player's ring on %s is %.2f:1, and %.2f:1 against its outline; need 3" % [name, floor, ring, Look.contrast(pal["ink"], outline)])
	# The tool switch: the tool in use stands on a plate of `glow`; the ring of the mark tool is drawn there in the
	# dark edge colour, whatever the look.
	expect(Look.contrast(Art.EDGE, pal["glow"]) >= 3.0, "%s: the ring of the mark tool on its plate is %.2f:1, need 3" % [name, Look.contrast(Art.EDGE, pal["glow"])])
	expect(Look.contrast(pal["ink"], pal["panel"]) >= 3.0, "%s: and on the button itself, when the screen tool is in use" % name)
	# The rings and bands of the hint: white inside a dark line.
	expect(Look.contrast(Color.WHITE, Art.EDGE) >= 3.0, "%s: a white ring in its dark line" % name)
	for src in [["art.gd", "Color(lattice, 0.75)"], ["art.gd", "Color(dark, 0.80)"], ["board_view.gd", "Color(pal[\"mark\"], 0.9)"],
			["tray.gd", "Art.EDGE if marking else ink"], ["art.gd", "Color(0, 0, 0, 0.55) if ink.get_luminance() > 0.5 else Color(1, 1, 1, 0.55)"],
			["board_view.gd", "ink = pal[\"floor\"]"]]:
		expect(FileAccess.get_file_as_string("res://scripts/" + src[0]).contains(src[1]), "%s mixes its colour as this test assumes: %s" % [src[0], src[1]])
