extends Button
## Beside the tools: what a tap puts down, a screen or a mark for "this stays open". A tap on it changes over.
## Both are always shown; the one in use stands on a light plate with a dark edge.

const Art = preload("res://scripts/art.gd")

var marking := false
var ink := Color.BLACK
var plate := Color.WHITE
var fill := Color.DARK_GREEN
var lattice := Color.GOLD


func _draw() -> void:
	var s := minf(size.y * 0.66, size.x * 0.36)
	for k in 2:
		var c := Vector2(size.x * (0.29 if k == 0 else 0.71), size.y * 0.5 - 1.0)
		var r := Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s))
		if (k == 1) == marking:
			draw_rect(r.grow(5.0), plate)
			draw_rect(r.grow(5.0), ink, false, 2.5)
		if k == 0:
			Art.screen(self, r, fill, lattice)
		else:
			Art.dot(self, c, s * 0.30, Art.EDGE if marking else ink, true)  # on its plate the ring is dark in both looks
