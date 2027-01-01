extends RefCounted
## Buttons: a tool with a drawn sign, and a wide key with words.

const P = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")


class Tool extends Button:
	var kind := ""

	func _draw() -> void:
		if kind != "help":
			Signs.draw(self, kind, size * 0.5, 13.0, get_theme_color(&"font_disabled_color" if disabled else &"font_color"))


static func box(fill: Color, edge: Color = P.CLEAR, width: int = 0, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func dress(b: Button, fill: Color, ink: Color, edge: Color, width: int, faint: Color = P.MUTED) -> void:
	b.add_theme_stylebox_override("normal", box(fill, edge, width))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.06), edge, width))
	var pressed := box(fill.darkened(0.16), edge, width)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", box(P.CLEAR, Color(faint, 0.5), 1))
	var ring := box(P.CLEAR, ink if fill.get_luminance() < 0.3 else P.INK, 3, 13)
	ring.set_expand_margin_all(3.0)
	b.add_theme_stylebox_override("focus", ring)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	b.add_theme_color_override("font_disabled_color", faint)


static func tool(kind: String, spoken: String, pressed: Callable, on_bench: bool = true) -> Tool:
	var key := Tool.new()
	key.kind = kind
	key.accessibility_name = spoken
	key.tooltip_text = spoken
	key.custom_minimum_size = Vector2(56, 56) if on_bench else Vector2(48, 48)
	key.focus_mode = Control.FOCUS_ALL
	if on_bench:
		dress(key, P.KEY, P.ON_BENCH, P.BENCH_EDGE, 1, Color(P.ON_BENCH, 0.62))
	else:
		dress(key, P.SHEET, P.INK, P.EDGE, 1)
	key.pressed.connect(pressed)
	return key


## kind: "primary", "bench" (light on the workbench) or "plain"; `chosen` draws a thick edge.
static func wide(text: String, pressed: Callable, kind: String = "plain", chosen: bool = false, px: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 50)
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # a finger that starts on a key can still scroll the sheet
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", px)
	match kind:
		"primary":
			dress(b, P.ACCENT, P.ON_ACCENT, P.INK, 0)
		"bench":
			dress(b, P.BRASS, P.INK, P.BENCH_EDGE, 1)
		_:
			dress(b, P.SHEET, P.INK, P.ACCENT if chosen else P.EDGE, 3 if chosen else 1)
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
