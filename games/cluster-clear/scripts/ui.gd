extends RefCounted
## The few kinds of control the game is built from, dressed in its own colours.

const Look = preload("res://scripts/kit/skin.gd")
const P = preload("res://scripts/palette.gd")

const TOUCH := 48.0
## The smallest text the game ever shows.
const SMALL := 16


static func label(parent: Node, text: String, size: int = 18, color: Color = P.INK, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var out := Label.new()
	out.text = text
	out.horizontal_alignment = align
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_theme_color_override("font_color", color)
	out.add_theme_font_override("font", font if font != null else P.text_font())
	out.add_theme_font_size_override("font_size", maxi(size, SMALL))
	out.add_theme_constant_override("line_spacing", 1)
	parent.add_child(out)
	return out


static func heading(parent: Node, text: String, size: int = 26) -> Label:
	return label(parent, text, size, P.INK, P.title_font())


## Styles: "primary" (the one thing to do), "plain" (driftwood), "bare" (no surface).
static func button(parent: Node, text: String, style: String = "plain", size: int = 19) -> Button:
	var out := Button.new()
	out.text = text
	out.custom_minimum_size = Vector2(TOUCH, TOUCH)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_theme_font_override("font", P.bold_font())
	out.add_theme_font_size_override("font_size", maxi(size, SMALL))
	dress(out, style)
	parent.add_child(out)
	return out


static func dress(b: BaseButton, style: String) -> void:
	var fill := P.DRIFT
	var ink := P.INK
	var edge := P.DRIFT_EDGE
	if style == "primary":
		fill = P.SEA
		ink = P.FOAM
		edge = P.SEA.darkened(0.3)
	elif style == "bare":
		fill = P.SAND
		edge = Color(0, 0, 0, 0)
	var pad := Vector4(12, 8, 12, 8)
	var normal := Look.box(fill, 14, edge, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	normal.border_width_bottom = 3 if style != "bare" else 0
	var pressed := Look.box(fill.darkened(0.08), 14, edge, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	var off := Look.box(P.SAND, 14, P.DRIFT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	var focus := Look.focus_ring(P.SEA if style != "primary" else P.INK, 14)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": pressed, "disabled": off, "focus": focus,
		"ink": ink, "ink_disabled": P.INK_SOFT})


## An on/off row.
static func switch(parent: Node, text: String, on: bool) -> CheckButton:
	var out := CheckButton.new()
	out.text = text
	out.button_pressed = on
	out.custom_minimum_size.y = TOUCH
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_theme_font_override("font", P.text_font())
	out.add_theme_font_size_override("font_size", 19)
	parent.add_child(out)
	dress_switch(out)
	return out


static func dress_switch(b: BaseButton) -> void:
	var pad := Vector4(12, 8, 12, 8)
	var row := Look.box(P.SHEET, 12, P.DRIFT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": row, "hover": row, "pressed": row, "disabled": row,
		"focus": Look.focus_ring(P.SEA, 12), "ink": P.INK, "ink_disabled": P.INK_SOFT})
	for icon in [["checked", true], ["unchecked", false], ["checked_mirrored", true], ["unchecked_mirrored", false]]:
		b.add_theme_icon_override(icon[0], knob(icon[1], String(icon[0]).ends_with("mirrored")))


## The drawing of a switch: a pill with a knob to one side, so on and off differ by place too.
static func knob(on: bool, mirrored: bool) -> ImageTexture:
	var image := Image.create(52, 30, false, Image.FORMAT_RGBA8)
	var track := P.SEA if on else P.DRIFT_EDGE
	var right := on != mirrored
	var center := Vector2(37 if right else 15, 15)
	for x in 52:
		for y in 30:
			var at := Vector2(x + 0.5, y + 0.5)
			var nearest := Vector2(clampf(at.x, 15.0, 37.0), 15.0)
			var alpha := clampf(14.5 - at.distance_to(nearest), 0.0, 1.0)
			var color := track
			if at.distance_to(center) < 11.0:
				color = P.FOAM
			image.set_pixel(x, y, Color(color, alpha))
	return ImageTexture.create_from_image(image)


static func gap(parent: Node, height: float) -> Control:
	var out := Control.new()
	out.custom_minimum_size.y = height
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out
