extends RefCounted
## The drawn marks of the Mexican Train table, shared by the board and the help sheet.


static func text_w(l: Label) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 2.0


## The open end of a train: the number the next tile must match. Gold with an arrow when the
## chosen tile fits here, solid ivory when a double must be covered, else a dashed box.
static func paint_end(ci: CanvasItem, r: Rect2, n: int, is_lit: bool, cover: bool, may: bool, h) -> void:
	var ivory: Color = h.ON_TABLE
	if is_lit or cover:
		var sb := StyleBoxFlat.new()
		sb.bg_color = h.GOLD if is_lit else ivory
		sb.set_corner_radius_all(6)
		ci.draw_style_box(sb, r)
		if is_lit:
			var x := r.end.x + 3.0
			var y := r.get_center().y
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + 9, y), Vector2(x, y - 8), Vector2(x, y + 8)]), h.GOLD)
	else:
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			ci.draw_dashed_line(c[i], c[(i + 1) % 4], Color(ivory, 0.62 if may else 0.4), 2.0, 6.0, true, true)
	ci.draw_string(h.f_num, Vector2(r.position.x, r.get_center().y + 9.0), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 25, h.INK if is_lit or cover else ivory)


## The Mexican Train's sign: a small engine.
static func engine(ci: CanvasItem, at: Vector2, col: Color, back: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(-4, -2), Vector2(24, 10)), col)
	ci.draw_rect(Rect2(at + Vector2(-4, -11), Vector2(10, 10)), col)
	ci.draw_rect(Rect2(at + Vector2(13, -9), Vector2(4, 8)), col)
	ci.draw_rect(Rect2(at + Vector2(-1, -8), Vector2(4, 4)), back)
	for x in [0.0, 8.0, 16.0]:
		ci.draw_circle(at + Vector2(x, 10), 4.0, col)
		ci.draw_circle(at + Vector2(x, 10), 1.6, back)


## An open train: a pennant on a pole.
static func flag(ci: CanvasItem, at: Vector2, cloth: Color, pole: Color) -> void:
	ci.draw_line(at + Vector2(-6, -13), at + Vector2(-6, 13), pole, 2.5, true)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -13), at + Vector2(11, -6.5), at + Vector2(-5, 0)]), cloth)


## A closed train: a lowered barrier.
static func barrier(ci: CanvasItem, at: Vector2, col: Color) -> void:
	ci.draw_line(at + Vector2(-8, -6), at + Vector2(-8, 11), col, 3.0, true)
	ci.draw_rect(Rect2(at + Vector2(-10, -5), Vector2(22, 6)), col)
	for x in [-4.0, 4.0]:
		ci.draw_line(at + Vector2(x, 1), at + Vector2(x + 4.0, -5), Color("#14261F"), 2.5, true)
