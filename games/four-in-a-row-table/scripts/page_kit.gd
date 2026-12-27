extends RefCounted
## The page's button styles and the drawn menu icon.

const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")


static func ghost(host, text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(clear, 24, (host.ON_PAGE as Color).darkened(0.25), 2, clear, 0, Vector2.ZERO, pad),
		"hover": Look.box((host.BOARD as Color), 24, (host.ON_PAGE as Color), 2, clear, 0, Vector2.ZERO, pad),
		"pressed": Look.box((host.CORAL as Color), 24, (host.CORAL_EDGE as Color), 2, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(clear, 24, (host.ON_PAGE as Color).darkened(0.6), 2, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring((host.GOLD as Color), 24), "ink": (host.ON_PAGE as Color), "ink_disabled": (host.ON_PAGE as Color).darkened(0.45)}, host.f_ui_bold, 18)
	return b


static func key_button(host, text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var clear := Color(0, 0, 0, 0)
	var normal := Look.key((host.CORAL as Color), 14, (host.CORAL_EDGE as Color), 4)
	var hover := Look.key((host.CORAL as Color).lightened(0.08), 14, (host.CORAL_EDGE as Color), 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box((host.CORAL_EDGE as Color), 14, (host.CORAL_EDGE as Color), 1, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box((host.BOARD as Color), 14, (host.BOARD as Color), 1, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring((host.ON_PAGE as Color), 14), "ink": (host.INK as Color), "ink_disabled": (host.BOARD_RIM as Color)}, host.f_ui_bold, 18)
	return b


static func spacer(ratio: float) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A long seat name ("Computadora", "Datamaskinen") steps down from its display size until it
## fits its chip, never below the 16 px floor; Larger text is respected as the starting size.
static func fit_seat_name(nm: Label) -> void:
	if nm.size.x <= 0.0 or nm.text == "":
		return
	if not nm.has_meta(&"_display_px"):
		nm.set_meta(&"_display_px", nm.get_theme_font_size("font_size"))
	var base: int = int(nm.get_meta(&"_display_px"))
	var px: int = int(round(base * Display.LARGE_SCALE)) if Display.large_text else base
	var f: Font = nm.get_theme_font("font")
	while px > 16 and f.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x:
		px -= 1
	# Still too long at 16 px: two lines, and the chip grows.
	var wraps := f.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wraps else TextServer.AUTOWRAP_OFF
	if nm.get_theme_font_size("font_size") != px:
		nm.add_theme_font_size_override("font_size", px)


## Three lines: the menu button's icon.
class MenuLines extends Control:
	var ink := Color.WHITE

	func _init(color: Color) -> void:
		ink = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := size / 2.0
		for dy in [-6.0, 0.0, 6.0]:
			draw_line(c + Vector2(-9.0, dy), c + Vector2(9.0, dy), ink, 2.5, true)
