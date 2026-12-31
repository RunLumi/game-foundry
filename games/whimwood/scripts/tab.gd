extends Button
## The front of one drawer: what is in it as a drawing, how many pieces are left, and a brass knob. The
## open drawer is filled. An empty one shows a check.

const Look = preload("res://scripts/kit/skin.gd")
const Cut = preload("res://scripts/cut.gd")

var pal: Dictionary = {}
var kind := 0  # 0 edges, 1 figures, 2 light, 3 middling, 4 dark
var left := 0
var open := false
var count_font: Font
var px := 17


func show_as(n: int, is_open: bool, font: Font, font_px: int) -> void:
	left = n
	open = is_open
	count_font = font
	px = font_px
	queue_redraw()


func _draw() -> void:
	if pal.is_empty() or count_font == null:
		return
	var ink: Color = pal["on_leaf"] if open else pal["ink"]
	var mid := Vector2(size.x / 2.0 - 12.0, size.y / 2.0)
	match kind:
		0:
			var r := Rect2(mid - Vector2(10, 10), Vector2(20, 20))
			draw_rect(r, Color(ink, 0.25))
			draw_polyline(PackedVector2Array([Vector2(r.position.x, r.end.y), r.position, Vector2(r.end.x, r.position.y)]), ink, 4.0)
		1:
			var pts := Transform2D(0.0, Vector2(17, 17), 0.0, mid - Vector2(1, 0)) * Cut.outline("bird")
			draw_colored_polygon(pts, ink)
		_:
			# How dark the pieces are: an empty, a half and a full disc. No colour to tell apart.
			draw_circle(mid, 10.0, Color("#F6EFD9"))
			if kind == 4:
				draw_circle(mid, 10.0, Color("#20170F"))
			elif kind == 3:
				var half := PackedVector2Array()
				for i in 17:
					half.append(mid + Vector2.RIGHT.rotated(PI * i / 16.0) * 10.0)
				draw_colored_polygon(half, Color("#20170F"))
			draw_arc(mid, 10.0, 0, TAU, 32, ink, 2.0, true)
	if left == 0:
		draw_polyline(PackedVector2Array([mid + Vector2(16, 0), mid + Vector2(21, 6), mid + Vector2(30, -6)]), ink, 3.0, true)
	else:
		draw_string(count_font, Vector2(mid.x + 16.0, mid.y + px * 0.36), str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
