extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface and marks at least 3:1.
## The six papers: each at least 3:1 against the dark edge drawn round it (Art.EDGE), also when it is the chosen,
## lighter one; the pin at least 3:1 on every paper; and every paper can be told from the cork, by its colour (3:1)
## or by an edge that is 3:1 against both.

const Palette = preload("res://scripts/palette.gd")
const Art = preload("res://scripts/art.gd")
const Board = preload("res://scripts/board.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["ink", "table"], ["soft", "table"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"]]
const MARKS := [["mark", "table"], ["mark", "ground"], ["main", "panel"], ["main", "table"]]
const CHOSEN := 0.35  # board_view.gd and help_art.gd draw the chosen paper this much lighter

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
	for name in ["day", "dusk"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.DUSK
		expect(Palette.tokens(name) == pal, "%s: tokens() gives this look" % name)
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
		papers(name, pal)
	for src in ["board_view.gd", "help_art.gd"]:
		expect(FileAccess.get_file_as_string("res://scripts/" + src).contains("lightened(%s)" % str(CHOSEN)), "%s draws the chosen paper %s lighter, as this test assumes" % [src, str(CHOSEN)])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func papers(name: String, pal: Dictionary) -> void:
	var all: Array = pal["papers"]
	expect(all.size() == Board.PAPERS and all.size() == 6, "%s: six papers (%d)" % [name, all.size()])
	var least_cork := 99.0
	var edge_cork := Look.contrast(Art.EDGE, pal["cork"])
	for i in all.size():
		var paper: Color = all[i]
		expect(paper.a == 1.0, "%s: paper %d hides the cork" % [name, i])
		for j in i:
			expect(paper != all[j], "%s: papers %d and %d are two colours" % [name, j, i])
		for light in [false, true]:
			var c: Color = paper.lightened(CHOSEN) if light else paper
			var what := "%s: %spaper %d" % [name, "the chosen " if light else "", i]
			var edge := Look.contrast(c, Art.EDGE)
			expect(edge >= 3.0, "%s against its edge is %.2f:1, need 3" % [what, edge])
			var pin := Look.contrast(pal["pin"], c)
			expect(pin >= 3.0, "%s: the pin on it is %.2f:1, need 3" % [what, pin])
			var cork := Look.contrast(c, pal["cork"])
			least_cork = minf(least_cork, cork)
			expect(cork >= 3.0 or (edge >= 3.0 and edge_cork >= 3.0), "%s is told from the cork: %.2f:1 by colour, its edge %.2f:1 against the paper and %.2f:1 against the cork; need 3 by colour or both by edge" % [what, cork, edge, edge_cork])
			# The hatching of a piece that has come away is the edge colour, half clear, on the paper.
			var hatch := Look.contrast(c.lerp(Art.EDGE, 0.55), c)
			expect(hatch >= 3.0, "%s: the lines of a loose piece are %.2f:1 on it, need 3" % [what, hatch])
	print("%s: papers against cork by colour at least %.2f:1; edge against cork %.2f:1" % [name, least_cork, edge_cork])
	# The rings of the hint and of the chosen pin: white inside a dark line.
	expect(Look.contrast(Color.WHITE, Art.EDGE) >= 3.0, "%s: a white ring in its dark line" % name)
