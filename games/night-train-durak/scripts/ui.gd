extends RefCounted
## Small builders for this game's text, buttons and switches, so every page uses the same
## two families and the same touch sizes. No layout lives here.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Look = preload("res://scripts/kit/skin.gd")


static func text(parent: Node, words: String, px: int = 17, ink: Color = Pal.INK, weight: int = 450,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Look.label(parent, words, Fonts.text(weight), maxi(px, 16), ink, align, true)
	l.add_theme_constant_override("line_spacing", 1)
	return l


static func title(parent: Node, words: String, px: int = 26, ink: Color = Pal.INK,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Look.label(parent, words, Fonts.display(600), px, ink, align, true)
	l.uppercase = true
	return l


## kind: "go" (signal green), "paper" (outlined on paper), "night" (amber on dark).
static func button(parent: Node, words: String, kind: String = "paper") -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(64, 50)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dress(b, kind)
	if parent != null:
		parent.add_child(b)
	return b


static func dress(b: Button, kind: String) -> void:
	var fill := Pal.PAPER
	var ink := Pal.INK
	var edge := Pal.INK
	match kind:
		"go":
			fill = Pal.GREEN_DARK
			ink = Color.WHITE
			edge = Color("#123B2A")
		"night":
			fill = Pal.LAMP
			ink = Pal.INK
			edge = Color("#8A5A1C")
		"chosen":
			fill = Pal.INK
			ink = Pal.PAPER
	var pad := Vector4(14, 8, 14, 8)
	Look.dress(b, {
		"normal": _lipped(fill, edge, pad),
		"hover": _lipped(fill.lightened(0.06), edge, pad),
		"pressed": Look.box(fill.darkened(0.1), 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(fill.lerp(Pal.RIM, 0.55), 12, Color(edge, 0.3), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(Pal.LAMP, 12),
		"ink": ink, "ink_disabled": Color(ink, 0.55),
	}, Fonts.text(650), 18)


static func _lipped(fill: Color, edge: Color, pad: Vector4) -> StyleBoxFlat:
	var s := Look.box(fill, 12, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	s.border_width_bottom = 4
	return s


static func switch(parent: Node, words: String, on: bool, node_name: String = "") -> CheckButton:
	var cb := CheckButton.new()
	if node_name != "":
		cb.name = node_name
	cb.text = words
	cb.button_pressed = on
	cb.custom_minimum_size = Vector2(0, 48)
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb.add_theme_font_override("font", Fonts.text(500))
	cb.add_theme_font_size_override("font_size", 17)
	cb.add_theme_color_override("font_color", Pal.INK)
	var flat := StyleBoxEmpty.new()
	flat.content_margin_top = 4
	flat.content_margin_bottom = 4
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		cb.add_theme_stylebox_override(state, flat)
	cb.add_theme_stylebox_override("focus", Look.focus_ring(Pal.GREEN_DARK, 8))
	Look.dress_switch(cb, Pal.GREEN_DARK, Color("#7E8590"))
	if parent != null:
		parent.add_child(cb)
	return cb


static func column(parent: Node, gap: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent != null:
		parent.add_child(v)
	return v


static func row(parent: Node, gap: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent != null:
		parent.add_child(h)
	return h


## Opens a web page, except in a headless test run.
static func open(url: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	OS.shell_open(url)
