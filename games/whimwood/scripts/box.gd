extends Button
## One box on the shelf: its lid, its title below, how far it is, and a figure for each finished size.

const Cut = preload("res://scripts/cut.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

const EDGE := 8.0
const TEXT_EDGE := 3.0  # titles may be a little wider than the lid
const TITLE_PX := 17

var pal: Dictionary = {}
var font: Font
var title := ""
var tex: Texture2D
var here := false
var marks: Array = []
var part := 0.0


func _ready() -> void:
	for k in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(k, Look.box(pal["panel"], 8, pal["leaf"] if here else pal["guide"], 3 if here else 1))
	add_theme_stylebox_override("focus", Look.focus_ring(pal["ink"], 8))
	resized.connect(_fit)
	_fit()


## The title's size: as large as the setting asks, smaller when a long word needs it, never under 16 px.
func _px() -> int:
	var px := int(round(TITLE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0)))
	if size.x < 60.0:
		return px  # not laid out yet
	while px > 16 and _widest_word(px) > size.x - 2.0 * TEXT_EDGE:
		px -= 1
	return px


func _widest_word(px: int) -> float:
	var widest := 0.0
	for word in title.replace("-", "- ").split(" ", false):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return widest


func _text_height() -> float:
	return font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, maxf(60.0, size.x - 2 * TEXT_EDGE), _px()).y


func _fit() -> void:
	var tall := (size.x - 2.0 * EDGE) * 4.0 / 3.0 + maxf(_text_height(), 2.0 * font.get_height(_px())) + 3.0 * EDGE
	if absf(custom_minimum_size.y - tall) > 0.5:
		custom_minimum_size.y = tall
	queue_redraw()


func _draw() -> void:
	var w := size.x - 2.0 * EDGE
	var lid := Rect2(EDGE, EDGE, w, w * 4.0 / 3.0)
	if tex != null:
		draw_texture_rect(tex, lid, false)
	else:
		draw_rect(lid, pal["bed"])
		for i in 7:
			var y := lid.position.y + lid.size.y * (i + 0.5) / 7.0
			draw_line(Vector2(lid.position.x, y), Vector2(lid.end.x, y + (i % 3 - 1) * 4.0), Color(pal["line"], 0.30), 1.0, true)
		draw_colored_polygon(Transform2D(0.0, Vector2.ONE * w * 0.36, 0.0, lid.get_center()) * Cut.outline("bird"), pal["wood"])
	draw_rect(lid, pal["tray_edge"], false, 1.5)
	if part > 0.0:
		var bar := Rect2(lid.position.x + 6, lid.end.y - 14, lid.size.x - 12, 8)
		draw_rect(bar.grow(2), pal["tray_edge"])
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), pal["brass"])
	var x := lid.end.x - 18.0
	for i in range(marks.size() - 1, -1, -1):
		if marks[i]:
			draw_circle(Vector2(x, lid.position.y + 18.0), 13.0, pal["tray_edge"])
			draw_colored_polygon(Transform2D(0.0, Vector2.ONE * (11.0 + 2.5 * i), 0.0, Vector2(x, lid.position.y + 18.0)) * Cut.outline("star"), pal["brass"])
			x -= 28.0
	draw_multiline_string(font, Vector2(TEXT_EDGE, lid.end.y + EDGE + font.get_ascent(_px())), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 2.0 * TEXT_EDGE, _px(), -1, pal["ink"])
