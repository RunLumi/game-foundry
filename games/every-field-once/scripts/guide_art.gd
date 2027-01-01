extends Control
## The small signs of the help page that are not a piece of land: the three buttons, the name of the map, a
## plot of the parish map and the cart. Pieces of land are drawn by field_map.gd itself (guide_page.gd).

const SignButton = preload("res://scripts/sign_button.gd")

var kind := ""
var pal: Dictionary = {}


func _draw() -> void:
	var c := size / 2.0
	var u := minf(size.x, size.y) / 52.0
	match kind:
		"back", "fingerpost", "bare":
			draw_rect(Rect2(c - Vector2(24, 22) * u, Vector2(48, 44) * u), pal["panel"])
			draw_rect(Rect2(c - Vector2(24, 22) * u, Vector2(48, 44) * u), pal["ink"], false, 2.0)
			SignButton.paint(self, kind, c, u * 0.8, pal["ink"])
		"place":  # the plate with the name of the map
			draw_rect(Rect2(c - Vector2(25, 12) * u, Vector2(50, 24) * u), pal["panel"])
			draw_rect(Rect2(c - Vector2(25, 12) * u, Vector2(50, 24) * u), pal["ink"], false, 2.0)
			draw_rect(Rect2(c + Vector2(-19, -2) * u, Vector2(24, 4) * u), pal["ink"])
			draw_circle(c + Vector2(12, 0) * u, 2.0 * u, pal["ink"])
			draw_rect(Rect2(c + Vector2(16, -2) * u, Vector2(4, 4) * u), pal["ink"])
		"plot":  # a plot with its road, and the tick beside its number
			var r := Rect2(c + Vector2(-16, -24) * u, Vector2(32, 32) * u)
			draw_rect(r.grow(2.0), pal["hedge"])
			draw_rect(Rect2(r.position, Vector2(r.size.x * 0.5, r.size.y)), pal["crop1"])
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, 0), Vector2(r.size.x * 0.5, r.size.y)), pal["crop0"])
			draw_line(r.position + Vector2(r.size.x * 0.5, 0), r.position + Vector2(r.size.x * 0.5, r.size.y), pal["hedge"], 2.0)
			var ring := Rect2(r.position + r.size * 0.25, r.size * 0.5)
			draw_rect(ring, pal["lane_edge"], false, 5.0 * u)
			draw_rect(ring, pal["lane"], false, 2.6 * u)
			var at := c + Vector2(0, 19) * u
			draw_polyline(PackedVector2Array([at + Vector2(-6, 0) * u, at + Vector2(-2, 5) * u, at + Vector2(8, -6) * u]), pal["ink"], 3.0 * u, true)
		"cart":
			draw_line(c + Vector2(-24, 0) * u, c + Vector2(24, 0) * u, pal["lane_edge"], 18.0 * u)
			draw_line(c + Vector2(-24, 0) * u, c + Vector2(24, 0) * u, pal["lane"], 12.0 * u)
			draw_rect(Rect2(c + Vector2(-12, -7) * u, Vector2(22, 14) * u), pal["cart"])
			draw_rect(Rect2(c + Vector2(-12, -7) * u, Vector2(22, 14) * u), pal["lane_edge"], false, 1.5)
			draw_circle(c + Vector2(15, 0) * u, 4.0 * u, pal["lane_edge"], true, -1.0, true)
