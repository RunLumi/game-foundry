extends SceneTree
## The deck (scripts/cards.gd): every rank has its usual number of pips inside the card; all twelve court figures are
## there and differ; every suit is a shape of its own that can be filled; every card has its own spoken name.

const Cards = preload("res://scripts/cards.gd")
const HandView = preload("res://scripts/hand_view.gd")
const Words = preload("res://scripts/words.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	for n in range(2, 11):
		expect(Cards.PIPS[n].size() == n, "%d has %d pips" % [n, Cards.PIPS[n].size()])
		var seen := {}
		for p in Cards.PIPS[n]:
			seen[str(p)] = true
			expect(p[0] in [0, 1, 2] and p[1] >= 0.0 and p[1] <= 1.0, "%d: a pip on the card" % n)
		expect(seen.size() == n, "%d: no two in one place" % n)
	for s in 4:
		var shape := Cards._shape(s)
		expect(shape.size() > 12 and not Geometry2D.triangulate_polygon(shape).is_empty(), "suit %d can be filled (%d points)" % [s, shape.size()])
		for p in shape:
			expect(absf(p.x) <= 0.52 and absf(p.y) <= 0.52, "suit %d stays in its square" % s)
		for o in s:
			expect(Cards._shape(o) != shape, "suits differ in shape, not only in colour")
	var img := Cards.COURTS.get_image()
	if img.is_compressed():
		img.decompress()
	var cell := Vector2i(img.get_width() / 4, img.get_height() / 3)
	var faces := {}
	for row in 3:
		for col in 4:
			var part := img.get_region(Rect2i(Vector2i(col, row) * cell, cell))
			var solid := 0
			for y in range(0, cell.y, 6):
				for x in range(0, cell.x, 6):
					solid += 1 if part.get_pixel(x, y).a > 0.5 else 0
			var share := solid * 36.0 / (cell.x * cell.y)
			expect(share > 0.3 and share < 0.95, "figure %d/%d is cut out of its paper (%.2f)" % [row, col, share])
			faces[part.get_data().hex_encode().md5_text()] = true
	expect(faces.size() == 12, "twelve figures, all different")
	expect(Cards.WHO.duplicate().size() == 4 and range(4).all(func(k: int) -> bool: return k in Cards.WHO), "each suit has its own")
	var names := {}
	for c in 52:
		names[Words.card(c)] = true
	expect(names.size() == 52, "fifty-two spoken names")
	expect(Words.card(12) == "Clubs, Ace" and Words.card(13 + 8) == "Diamonds, 10" and Words.card(39 + 9) == "Spades, Jack", "and they are right")
	expect(HandView.sorted([0, 12, 13, 25, 26, 39, 51]) == [51, 39, 26, 12, 0, 25, 13], "the hand: spades, hearts, clubs, diamonds, each from the top")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
