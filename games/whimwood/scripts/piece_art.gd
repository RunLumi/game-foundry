extends RefCounted
## Draws one wooden piece: its shadow, the birch under the paint, the painted face, the saw's kerf and a
## thin light on the upper edge. Used by the board, the drawers and the hand.

const Display = preload("res://scripts/kit/display.gd")
const Cut = preload("res://scripts/cut.gd")


static func place(points: PackedVector2Array, at: Vector2, k: float) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(k, k), 0.0, at) * points


## `at` is where the picture's own upper left corner would be, `k` the pixels of one board unit.
static func draw(on: CanvasItem, piece: Dictionary, at: Vector2, k: float, tex: Texture2D, pal: Dictionary, lift: float) -> void:
	var pts := place(piece["poly"], at, k)
	var tri: PackedInt32Array = piece["tri"]
	if lift > 0.0:
		_fill(on, place(piece["poly"], at + Vector2(0, 2.0 + lift), k), tri, Color(0, 0, 0, 0.26))
		_fill(on, place(piece["poly"], at + Vector2(0, 2.2), k), tri, pal["wood"])
	var uv := PackedVector2Array()
	for p: Vector2 in piece["poly"]:
		uv.append(Vector2(p.x / Cut.W, p.y / Cut.H))
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), tri, pts, PackedColorArray([Color.WHITE]), uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
	var ring := pts.duplicate()
	ring.append(pts[0])
	if Display.high_contrast:
		on.draw_polyline(ring, Color.WHITE, 4.0, true)
		on.draw_polyline(ring, Color.BLACK, 2.0, true)
		return
	on.draw_polyline(Transform2D(0.0, Vector2(0.3, 0.8)) * ring, Color(1, 1, 1, 0.26), 0.9, true)
	on.draw_polyline(ring, Color(pal["kerf"], 0.80), 1.1, true)


static func ring(on: CanvasItem, points: PackedVector2Array, at: Vector2, k: float, pal: Dictionary, wide: float = 3.0) -> void:
	var pts := place(points, at, k)
	pts.append(pts[0])
	on.draw_polyline(pts, pal["halo"], wide + 3.0, true)
	on.draw_polyline(pts, pal["mark"], wide, true)


static func _fill(on: CanvasItem, pts: PackedVector2Array, tri: PackedInt32Array, c: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), tri, pts, PackedColorArray([c]))
