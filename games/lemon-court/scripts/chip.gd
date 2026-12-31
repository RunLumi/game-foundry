extends Button
## One of the others at the table: a painted plate, how many tiles are left, and a ring when it is their turn.

var pal: Dictionary = {}
var who := ""
var left := 0
var turn := false
var count_font: Font
var px := 20
var plate: Texture2D


func show_as(tiles: int, is_turn: bool, font: Font, font_px: int) -> void:
	left = tiles
	turn = is_turn
	count_font = font
	px = font_px
	plate = load("res://assets/%s.png" % who)
	queue_redraw()


## As wide as a plate of 42 and two digits need, or `room` when there is less: then the plate is smaller.
func fit(room: float) -> void:
	custom_minimum_size.x = clampf(room, 52.0, 42.0 + digits() + 15.0)


func digits() -> float:
	return count_font.get_string_size("00", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _draw() -> void:
	if pal.is_empty() or count_font == null:
		return
	var text := str(left)
	var wide := count_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var d := clampf(size.x - digits() - 13.0, 16.0, 42.0)
	var c := Vector2(5.0 + d / 2.0, size.y / 2.0)
	draw_texture_rect(plate, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
	draw_arc(c, d / 2.0 + 1.0, 0, TAU, 48, pal["mark"] if turn else pal["guide"], 3.5 if turn else 1.0, true)
	var from := c.x + d / 2.0 + 3.0
	draw_string(count_font, Vector2(from + (size.x - from - 4.0 - wide) / 2.0, size.y / 2.0 + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["ink"])
