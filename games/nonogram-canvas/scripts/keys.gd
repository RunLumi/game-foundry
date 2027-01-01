extends RefCounted
## Buttons and labels. "room" keys lie on the dark wall, "paper" keys on the sheets.

const P = preload("res://scripts/palette.gd")
const Signs = preload("res://scripts/signs.gd")


## A key with a drawn sign. `chosen` is for the tools: a light plate with a coral bar under the sign.
class SignKey extends Button:
	var kind := ""
	var chosen := false:
		set(value):
			chosen = value
			Keys_dress(self, value)
			queue_redraw()

	static func Keys_dress(key: Button, on: bool) -> void:
		var maker: GDScript = load("res://scripts/keys.gd")
		if on:
			maker.dress(key, P.PAPER, P.INK, P.PAPER, 2)
		else:
			maker.dress(key, P.KEY, P.ON_WALL, P.KEY_EDGE, 2)

	func _draw() -> void:
		var ink: Color = get_theme_color(&"font_disabled_color") if disabled else get_theme_color(&"font_color")
		if kind != "help":
			Signs.sign(self, kind, size * 0.5 - Vector2(0, 3.0 if chosen else 0.0), 13.0, ink)
		if chosen:
			draw_rect(Rect2(size.x * 0.24, size.y - 10.0, size.x * 0.52, 4.0), P.LEAD)


static func box(fill: Color, edge: Color = P.CLEAR, width: int = 0, radius: int = 8) -> StyleBoxFlat:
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


static func dress(b: Button, fill: Color, ink: Color, edge: Color, width: int) -> void:
	b.add_theme_stylebox_override("normal", box(fill, edge, width))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.06), edge, width))
	var pressed := box(fill.darkened(0.16), edge, width)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", box(P.CLEAR, Color(edge, 0.35), 1))
	var on_wall: bool = fill in [P.KEY, P.WALL] or edge == P.PAPER
	var ring := box(P.CLEAR, P.ON_WALL if on_wall else P.INK, 3, 11)
	ring.set_expand_margin_all(4.0)
	b.add_theme_stylebox_override("focus", ring)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	b.add_theme_color_override("font_disabled_color", P.EDGE)


static func sign_key(kind: String, spoken: String, pressed: Callable) -> SignKey:
	var key := SignKey.new()
	key.kind = kind
	key.chosen = false
	key.accessibility_name = spoken
	key.tooltip_text = spoken
	key.custom_minimum_size = Vector2(52, 54)
	key.add_theme_font_size_override("font_size", 16)
	key.focus_mode = Control.FOCUS_ALL
	key.pressed.connect(pressed)
	return key


## kind: "lead" (the one filled key), "room" or "paper"; `chosen` draws a thick edge.
static func wide(text: String, pressed: Callable, kind: String = "paper", chosen: bool = false, px: int = 18) -> Button:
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
		"lead":
			dress(b, P.LEAD, P.ON_LEAD, P.LEAD, 0)
		"room":
			dress(b, P.WALL, P.ON_WALL, P.KEY_EDGE, 1)
		_:
			dress(b, P.PAPER_CARD, P.INK, P.LEAD if chosen else P.EDGE, 3 if chosen else 1)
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
