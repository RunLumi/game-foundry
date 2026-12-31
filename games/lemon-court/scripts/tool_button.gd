extends Button
## A square button with a drawing: undo, hint, results or sort. The sort button shows the order you get.

const TileArt = preload("res://scripts/tile_art.gd")

var kind := ""
var ink := Color.BLACK
var glow := Color.YELLOW
var on := false
var by_number := false
var count_font: Font


func _draw() -> void:
	draw_kind(self, kind, size / 2.0, Color(ink, 0.35) if disabled else ink, glow, on, by_number, count_font)


static func draw_kind(ci: CanvasItem, what: String, c: Vector2, tint: Color, lit: Color, is_on: bool, numbers: bool, font: Font) -> void:
	match what:
		"undo":
			ci.draw_arc(c + Vector2(1, 3), 9.0, -PI * 0.95, PI * 0.45, 24, tint, 3.0, true)
			var tip := c + Vector2(-8, 1)
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -2), tip + Vector2(6, -3), tip + Vector2(0, 7)]), tint)
		"hint":
			ci.draw_circle(c + Vector2(0, -3), 9.0, lit if is_on else Color(lit, 0.45), true, -1.0, true)
			ci.draw_arc(c + Vector2(0, -3), 9.0, 0, TAU, 32, tint, 2.5, true)
			for y in [9, 13]:
				ci.draw_line(c + Vector2(-4, y), c + Vector2(4, y), tint, 2.5, true)
		"results":  # three bars: who got what
			for i in 3:
				var h: float = [12.0, 20.0, 8.0][i]
				ci.draw_rect(Rect2(c + Vector2(-13 + i * 9.5, 11 - h), Vector2(7, h)), tint)
		"sort":
			# Three small tiles: 7 7 7 in three colours, or 7 8 9 in one.
			for i in 3:
				var r := Rect2(c + Vector2(-21 + i * 14.5, -11), Vector2(13, 22))
				ci.draw_rect(r, Color("#FFF8E7"))
				ci.draw_rect(r, tint, false, 1.0)
				var text := "7" if numbers else str(7 + i)
				var col := TileArt.ink(i if numbers else 0)
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x if font != null else 8.0
				if font != null:
					ci.draw_string(font, r.position + Vector2((13 - w) / 2.0, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
