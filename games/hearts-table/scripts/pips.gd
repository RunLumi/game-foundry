extends Control
## Points taken this hand as shapes, not words: one small drawn heart per heart
## taken, and a pill with Q and a spade once the queen of spades is taken. With nothing taken
## the strip shows a short dash. The accessible name says it in words.

const I18n = preload("res://scripts/i18n.gd")
const Marks = preload("res://scripts/marks.gd")
const PILL := Vector2(36, 18)

var hearts := -1
var queen := false
var ink := Color("#2A1F24")
var rose := Color("#B3263F")
var font: Font = null
var dot := 8.0


func set_state(h: int, q: bool) -> void:
	if h == hearts and q == queen:
		return
	hearts = h
	queen = q
	var pts := hearts + (13 if queen else 0)
	if pts == 0:
		accessibility_name = I18n.t("No points this hand")
	else:
		# Singular and plural are separate keys, so each language picks its own noun form.
		var some := I18n.t("%d heart") % hearts if hearts == 1 else I18n.t("%d hearts") % hearts
		if queen:
			var both: Array = [some] if hearts > 0 else []
			both.append(I18n.t("the queen of spades"))
			some = I18n.t("Took %s: %d points") % [(" %s " % I18n.t("and")).join(both), pts]
		accessibility_name = some
	tooltip_text = accessibility_name
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, 30)


func _draw() -> void:
	var f: Font = font if font != null else get_theme_default_font()
	var n := maxi(hearts, 0)
	if n == 0 and not queen:
		draw_line(Vector2(size.x * 0.5 - 6, size.y * 0.5), Vector2(size.x * 0.5 + 6, size.y * 0.5), Color(ink, 0.45), 2.0)
		return
	var pill_w := PILL.x if queen else 0.0
	var s := dot
	var step := s + 3.0
	var per_row := maxi(1, int((size.x + 3.0) / step))
	# Row 0 holds hearts; row 1 holds the rest of the hearts, then the queen pill.
	var rest := maxi(0, n - per_row)
	if rest * step + pill_w > size.x:
		s = maxf(5.0, s * 0.7)
		step = s + 2.0
		per_row = maxi(1, int((size.x + 2.0) / step))
		rest = maxi(0, n - per_row)
	var row_h := 15.0
	var two_rows := rest > 0 or (queen and n > 0)
	var y0 := size.y * 0.5 - (row_h * 0.5 if two_rows else 0.0)
	var first := mini(n, per_row)
	var x0 := (size.x - (first * step - 3.0)) * 0.5
	for k in first:
		Marks.heart(self, Vector2(x0 + k * step + s * 0.5, y0), s, rose)
	var y1 := y0 + row_h if n > 0 else size.y * 0.5
	var w1 := rest * step + pill_w
	var x1 := (size.x - w1) * 0.5
	for k in rest:
		Marks.heart(self, Vector2(x1 + k * step + s * 0.5, y1), s, rose)
	if queen:
		Marks.queen_pill(self, Rect2(Vector2(x1 + rest * step, y1 - PILL.y * 0.5), PILL), f, rose)
