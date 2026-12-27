extends Control
const I18n = preload("res://scripts/i18n.gd")
## Bid and tricks as shapes, not words: one ring per trick bid, filled as tricks
## are won; tricks past the bid show as small squares (bags). A Nil bid draws a
## "Nil" pill that crosses out once the Nil player takes a trick. Before the bid
## the strip shows three small dots (waiting). The accessible name says it all.
## A high count (13 rings and bags) shrinks, then wraps to two rows, so nothing is drawn
## outside the control.

var bid := -1
var taken := 0
var ink := Color("#EAF1EC")
var fill := Color("#F2C14E")
var bad := Color("#E07A5F")
var font: Font = null
var dot := 9.0


func set_state(b: int, t: int) -> void:
	if b == bid and t == taken:
		return
	bid = b
	taken = t
	if bid < 0:
		accessibility_name = I18n.t("Waiting to bid")
	elif bid == 0:
		accessibility_name = I18n.t("Nil, took %d") % taken
	else:
		accessibility_name = I18n.t("Bid %d, took %d") % [bid, taken]
	tooltip_text = accessibility_name
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, dot + 4)


func _draw() -> void:
	var y := size.y * 0.5
	var n := maxi(bid, 0)
	var extra := maxi(0, taken - n) if bid > 0 else 0
	var count := n + extra
	if bid < 0:
		for i in 3:
			draw_circle(Vector2(size.x * 0.5 + (i - 1) * 8.0, y), 2.0, Color(ink, 0.7))
		return
	if bid == 0:
		_draw_nil(y)
		return
	var lay := _layout(count)
	var d: float = lay["dot"]
	var gap: float = lay["gap"]
	var per_row: int = lay["per_row"]
	var rows := ceili(float(count) / per_row)
	for i in count:
		var row := i / per_row
		var in_row := mini(per_row, count - row * per_row)
		var x0 := (size.x - (in_row * (d + gap) - gap)) * 0.5
		var c := Vector2(x0 + (i - row * per_row) * (d + gap) + d * 0.5, y + (row - (rows - 1) * 0.5) * (d + 2.0))
		if i < n:
			if i < taken:
				draw_circle(c, d * 0.5, fill)
			draw_arc(c, d * 0.5, 0, TAU, 20, ink, 1.6, true)
		else:
			draw_rect(Rect2(c - Vector2(d, d) * 0.35, Vector2(d, d) * 0.7), bad)


## One row when the dots fit at a usable size; otherwise two rows of dots.
func _layout(count: int) -> Dictionary:
	var gap := 3.0
	var single := minf(dot, (size.x + gap) / count - gap)
	if single >= 6.0:
		return {"dot": single, "gap": gap, "per_row": count}
	var per_row := ceili(count / 2.0)
	var d := minf(dot, minf((size.x + 2.0) / per_row - 2.0, (size.y - 2.0) * 0.5))
	return {"dot": maxf(d, 4.0), "gap": 2.0, "per_row": per_row}


func _draw_nil(y: float) -> void:
	var f: Font = font if font != null else get_theme_default_font()
	var w := f.get_string_size(I18n.t("Nil"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var pill := Rect2(Vector2((size.x - w) * 0.5 - 8, y - 11), Vector2(w + 16, 22))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = ink if taken == 0 else bad
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(11)
	draw_style_box(sb, pill)
	draw_string(f, pill.position + Vector2(8, 16), I18n.t("Nil"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	if taken > 0:
		draw_line(pill.position + Vector2(4, pill.size.y - 3), pill.end - Vector2(4, pill.size.y - 3), bad, 2.5)
