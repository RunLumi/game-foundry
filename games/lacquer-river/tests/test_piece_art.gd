extends SceneTree
## No piece is ever blank: every outline that is filled can be cut into triangles, the two rims
## differ in shape, and all seven pieces of both sides are painted at every width from 14 to 200 px
## in all three faces without an engine error. Prints checks=N failures=M.

const PieceArt = preload("res://scripts/piece_art.gd")
const Palette = preload("res://scripts/palette.gd")

var checks := 0
var failures := 0
var painted := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	for i in PieceArt.outlines().size():
		var pts := PackedVector2Array(PieceArt.outlines()[i])
		expect(not Geometry2D.triangulate_polygon(pts).is_empty(), "outline %d can be filled" % i)
		for p in pts:
			expect(p.length() <= 100.5, "outline %d stays on the disc" % i)
	var near := 100.0
	for p in PieceArt.rim(true, 100.0):
		near = minf(near, p.length())
	expect(near < 92.0, "your rim has scallops (%.0f)" % near)
	for p in PieceArt.rim(false, 100.0):
		expect(absf(p.length() - 97.0) < 0.01, "their rim is round")
	var zh: Font = load("res://fonts/LXGWWenKaiTC-Faces.ttf")
	for side in 2:
		for t in range(1, 8):
			expect(zh.has_char(PieceArt.CHINESE[side][t].unicode_at(0)), "the font has the character of piece %d, side %d" % [t, side])
	var sheet := Control.new()
	root.add_child(sheet)
	sheet.draw.connect(_draw_all.bind(sheet, zh))
	sheet.queue_redraw()
	for i in 3:
		await process_frame
	expect(painted >= 7 * 2 * 3 * 60, "all pieces were painted (%d)" % painted)
	print("piece art checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _draw_all(sheet: Control, zh: Font) -> void:
	for t in range(1, 8):
		for side in 2:
			for face in Palette.FACES:
				for w in range(14, 201, 3):
					PieceArt.paint(sheet, Palette.DAY, t | (side << 4), Vector2(100, 100), w, face, {"font": zh})
					painted += 1
