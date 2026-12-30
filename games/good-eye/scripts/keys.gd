extends RefCounted
## The two kinds of buttons: a key with a drawn sign, and a wide button with words.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")


class IconKey extends Button:
	var kind := ""
	var direction := Vector2.DOWN
	## A ring round the key that the hint points at (shape, not colour alone).
	var lit := false:
		set(value):
			lit = value
			queue_redraw()

	func _draw() -> void:
		var ink: Color = get_theme_color(&"font_disabled_color") if disabled else get_theme_color(&"font_color")
		if kind != "help":
			Icons.paint(self, kind, size * 0.5, 13.0, ink, direction)
		if lit:
			draw_arc(size * 0.5, minf(size.x, size.y) * 0.5 - 2.0, 0.0, TAU, 40, P.INK, 3.0, true)
			var top := Vector2(size.x * 0.5, -3.0)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-8, -9), top + Vector2(8, -9), top]), P.INK)


static func box(fill: Color, edge: Color = P.CLEAR, width: int = 0, radius: int = 16, lip: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	if lip > 0:
		style.border_width_bottom = lip
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func _dress(b: Button, fill: Color, ink: Color, edge: Color, width: int, lip: int) -> void:
	b.add_theme_stylebox_override("normal", box(fill, edge, width, 16, lip))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.06) if fill.a > 0.0 else P.PAGE_ALT, edge, width, 16, lip))
	var pressed := box(fill.darkened(0.12) if fill.a > 0.0 else P.PAGE_ALT, edge, width, 16)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", box(P.CLEAR))
	var ring := box(P.CLEAR, P.INK, 3, 19)
	ring.set_expand_margin_all(3.0)
	b.add_theme_stylebox_override("focus", ring)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	b.add_theme_color_override("font_disabled_color", Color(P.MUTED, 0.55))


static func icon(kind: String, spoken: String, pressed: Callable) -> IconKey:
	var key := IconKey.new()
	key.kind = kind
	key.accessibility_name = spoken
	key.tooltip_text = spoken
	key.custom_minimum_size = Vector2(48, 52)
	key.add_theme_font_size_override("font_size", 16)
	key.focus_mode = Control.FOCUS_ALL
	_dress(key, P.PAGE_ALT, P.INK, P.LINE, 1, 3)
	key.pressed.connect(pressed)
	return key


## kind: "primary" (cobalt) or "plain"; `chosen` draws a thick edge.
static func wide(text: String, pressed: Callable, kind: String = "plain", chosen: bool = false, px: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", px)
	if kind == "primary":
		_dress(b, P.COBALT, P.WHITE, P.COBALT_DEEP, 0, 4)
	else:
		_dress(b, P.PAGE_ALT, P.INK, P.INK if chosen else P.LINE, 3 if chosen else 1, 0)
	b.pressed.connect(pressed)
	return b


static func label(parent: Node, text: String, font: Font, px: int, ink: Color = P.INK,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", ink)
	if parent != null:
		parent.add_child(l)
	return l
