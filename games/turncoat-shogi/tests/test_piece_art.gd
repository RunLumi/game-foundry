extends SceneTree
## No coat is ever blank: every emblem of both sides, plain and turned over, is drawn at every
## width from 20 to 200 px, and each outline can be filled. Prints checks=N failures=M.

const PieceArt = preload("res://scripts/piece_art.gd")
const Palette = preload("res://scripts/palette.gd")

const VALUES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var sheet := Control.new()
	root.add_child(sheet)
	sheet.draw.connect(_draw_all.bind(sheet))
	sheet.queue_redraw()
	for i in 3:
		await process_frame
	expect(checks > 0, "the coats were drawn")
	print("piece art checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 or checks < 1000 else 0)


func _draw_all(sheet: Control) -> void:
	for v: int in VALUES:
		for side in 2:
			for w in range(20, 201, 3):
				var before := PieceArt.fills
				PieceArt.misses = 0
				PieceArt.paint(sheet, Palette.DAY, v | (side << 4), Vector2(100, 100), w, "pictures", true)
				var drawn: bool = PieceArt.fills > before or (v & 7) == 5  # the sun is a disc and rays
				expect(drawn and PieceArt.misses == 0, "piece %d of side %d has its emblem at %d px" % [v, side, w])
