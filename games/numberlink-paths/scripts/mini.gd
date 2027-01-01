extends RefCounted
## Small drawings of a board for the books, and the sign of how far it is.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")


## The stops of a board in their colors; with `done` also the tracks.
static func board(on: CanvasItem, level: Dictionary, room: Rect2, done: bool) -> void:
	var side := minf(room.size.x / level["w"], room.size.y / level["h"])
	var from := room.position + (room.size - Vector2(level["w"], level["h"]) * side) * 0.5
	var spot := func(c: int) -> Vector2: return from + Vector2(c % int(level["w"]) + 0.5, c / int(level["w"]) + 0.5) * side
	on.draw_rect(Rect2(from, Vector2(level["w"], level["h"]) * side), P.STREET)
	for k in level["stops"].size():
		var color := P.line(k)
		if done:
			on.draw_polyline(PackedVector2Array(level["answer"][k].map(spot)), color, side * 0.6)
		for cell in level["stops"][k]:
			on.draw_circle(spot.call(cell), side * 0.42, color, true, -1.0, true)


## "done" a filled disc with a tick, "begun" half a disc, "open" a ring.
static func mark(on: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	if kind == "done":
		on.draw_circle(c, r, P.LEAD, true, -1.0, true)
		Icons.tick(on, c, r * 1.15, P.ON_LEAD)
		return
	on.draw_arc(c, r - 1.0, 0.0, TAU, 32, P.EDGE, 2.0, true)
	if kind == "begun":
		var half := PackedVector2Array()
		for i in 17:
			half.append(c + Vector2.from_angle(PI * (0.5 + i / 16.0)) * (r - 1.0))
		on.draw_colored_polygon(half, P.LEAD)
