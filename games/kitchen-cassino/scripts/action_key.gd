extends Button
## The button that makes the move: a drawn picture of what will happen beside the words and
## the sum.

const Tokens = preload("res://scripts/theme.gd")
const Icons = preload("res://scripts/icons.gd")

const ICON := 36.0
## Narrower buttons carry words only: the picture would leave no room for the sum.
const PICTURE_FROM := 150.0

var kind := "lay"
var pictured := true


static func text_px(width: float) -> int:
	return Tokens.px(18 if width >= PICTURE_FROM else 16)


## How tall a button of `width` must be to hold `words`.
static func height_for(words: String, width: float) -> float:
	var sides := ICON + 14.0 if width >= PICTURE_FROM else 12.0
	var text := Tokens.bold_font().get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, width - sides, text_px(width))
	return ceilf(text.y) + 8.0


func setup(icon_kind: String, words: String, width: float, fill: Color, ink: Color) -> void:
	kind = icon_kind
	pictured = width >= PICTURE_FROM
	text = words
	accessibility_name = words
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clip_text = false
	focus_mode = Control.FOCUS_ALL
	var normal := Tokens.flat(fill, 10, fill.darkened(0.3), 1, 3, 6)
	normal.border_width_bottom = 5
	var down := Tokens.flat(fill.darkened(0.08), 10, fill.darkened(0.4), 1, 1, 6)
	down.border_width_top = 4
	if pictured:
		normal.content_margin_left = ICON + 8.0
		down.content_margin_left = ICON + 8.0
	for k in ["normal", "hover", "disabled"]:
		add_theme_stylebox_override(k, normal)
	add_theme_stylebox_override("pressed", down)
	add_theme_stylebox_override("hover_pressed", down)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.INK
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(10)
	add_theme_stylebox_override("focus", ring)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(k, ink)
	add_theme_font_override("font", Tokens.bold_font())
	add_theme_font_size_override("font_size", text_px(width))
	add_theme_constant_override("line_spacing", -3)


func _draw() -> void:
	if pictured:
		Icons.draw(self, kind, Rect2(6, (size.y - ICON) / 2.0, ICON, ICON), get_theme_color("font_color"))
