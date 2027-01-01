extends RefCounted
## Builds the play screen once per language or look. From the top: the street sign (it opens the row), "?" and
## the menu; the house, which gets all the room that is left; the pavement with one sentence and the buttons.
## Containers size everything; fit() only chooses font sizes.

const HouseView = preload("res://scripts/house_view.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Stars = preload("res://scripts/sky.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const EDGE := 10
const KEY := 52.0  # the height of every button on the play screen: 44 points on a phone 320 points wide


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var sky := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, pal["sky_top"])
	grad.set_color(1, pal["sky_low"])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 4
	tex.height = 128
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(sky)
	var stars := Stars.new()
	stars.star = pal["star"]
	stars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(stars)
	host.under = ColorRect.new()  # the pavement goes on below the safe area
	host.under.color = pal["ground"]
	host.under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.under.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	host.add_child(host.under)
	host.frame = MarginContainer.new()
	host.frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		host.frame.add_theme_constant_override("margin_" + side, 0)
	host.add_child(host.frame)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	host.frame.add_child(page)
	page.add_child(_header(host))
	host.house_view = HouseView.new()
	host.house_view.pal = pal
	host.house_view.number_font = host.f_ui_bold
	host.house_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.house_view.custom_minimum_size.y = 120
	host.house_view.clip_contents = true
	page.add_child(host.house_view)
	page.add_child(_pavement(host))
	host.page_layer = _layer(host, 100)


## Takes the old screen away.
static func clear(host) -> void:
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls, and those connections outlive them.
	var resized_signal: Signal = host.get_viewport().size_changed
	for conn in resized_signal.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or (arg is Node and gone.any(func(g: Node) -> bool: return g == arg or g.is_ancestor_of(arg))):
				resized_signal.disconnect(cb)
				break
	for c in gone:
		host.remove_child(c)
		c.queue_free()


static func _header(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.sign_btn = Button.new()
	host.sign_btn.custom_minimum_size = Vector2(120, KEY)
	host.sign_btn.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_BEGIN
	host.sign_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var plate := func(edge: int) -> StyleBoxFlat: return Look.box(host.pal["sign"], 9, host.pal["on_sign"], edge, Color(0, 0, 0, 0.3), 4, Vector2(0, 2), Vector4(16, 6, 16, 6))
	Look.dress(host.sign_btn, {"normal": plate.call(2), "hover": plate.call(3), "pressed": plate.call(4), "disabled": plate.call(2),
		"focus": Look.focus_ring(host.pal["ring"], 9), "ink": host.pal["on_sign"], "ink_disabled": host.pal["on_sign"]}, host.f_title, 20)
	for c in ["font_pressed_color", "font_hover_pressed_color", "font_hover_color", "font_focus_color"]:
		host.sign_btn.add_theme_color_override(c, host.pal["on_sign"])
	on(host, host.sign_btn, func() -> void: host.pages.open_houses())
	row.add_child(host.sign_btn)
	host.help_btn = button(host, "?", I18n.t("Help"), KEY)
	font_px(host.help_btn, 24)
	on(host, host.help_btn, func() -> void: host.pages.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = icon(host, "menu", "Menu", KEY)
	on(host, host.menu_btn, func() -> void: host.pages.open_menu())
	row.add_child(host.menu_btn)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", EDGE)
	m.add_theme_constant_override("margin_right", EDGE)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 2)
	m.add_child(row)
	return m


## The sentence, and under it undo, hint and start over; or, when the house sleeps, the way to the next one.
static func _pavement(host) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(host.pal["ground"], 0, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 2, 12, 10)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	host.sentence = Look.label(v, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, true)
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	host.undo_btn = icon(host, "undo", "Undo", 72)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	host.hint_btn = icon(host, "hint", "Hint", 72)
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.again_btn = icon(host, "again", "Start this house again", 72)
	on(host, host.again_btn, func() -> void: host.on_again())
	host.next_btn = button(host, "", "", 150)
	dress(host, host.next_btn, true)
	host.next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.next_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	on(host, host.next_btn, func() -> void: host.on_next())
	for b in [host.undo_btn, host.hint_btn, host.again_btn, host.next_btn]:
		row.add_child(b)
	return panel


static func icon(host, kind: String, spoken: String, w: float) -> Button:
	var b := IconButton.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.faint = host.pal["guide"]
	b.glow = host.pal["lit"]
	b.accessibility_name = I18n.t(spoken)
	b.tooltip_text = ""
	b.custom_minimum_size = Vector2(w, KEY)
	dress(host, b, false)
	return b


static func _layer(host, z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	host.add_child(c)
	return c


static func button(host, text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, KEY)
	dress(host, b, false)
	return b


## A lozenge with a fine edge; the main one is filled with the lamp colour of the look.
static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	var shape := func(f: Color, edge: Color, wide: int) -> StyleBoxFlat: return Look.box(f, 16, edge, wide, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
	Look.dress(b, {"normal": shape.call(fill, pal["ink"], 2), "hover": shape.call(fill, pal["ink"], 3),
		"pressed": shape.call(pal["main"], pal["ink"], 3), "disabled": shape.call(pal["ground"], pal["guide"], 1),
		"focus": Look.focus_ring(pal["ink"], 16), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())


# ── sizes of words ──────────────────────────────────────────────────────────
## Sets a control's size in base points. Display scales that base for Larger text.
static func font_px(c: Control, px: int) -> void:
	if c.get_meta(&"_display_px", 0) == px and c.get_theme_font_size(&"font_size") == shown(px):
		return
	c.set_meta(&"_display_px", px)
	c.add_theme_font_size_override(&"font_size", shown(px))


static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px


## The sign takes what the two buttons leave, and a name too long for one line at the smallest size goes on two
## (never cut off); the sentence always has the room of two lines, so that the house does not jump when the words
## change; the pavement reaches the lower edge of the glass.
static func fit(host) -> void:
	if host.frame == null or host.sentence == null:
		return
	var wide: float = host.get_viewport_rect().size.x + host.frame.offset_right - host.frame.offset_left
	var room: float = wide - 2.0 * EDGE - 2.0 * KEY - 2.0 * 8.0 - 36.0
	var px := 20
	while px > 16 and host.f_title.get_string_size(host.sign_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room:
		px -= 1
	font_px(host.sign_btn, px)
	var over: bool = host.f_title.get_string_size(host.sign_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room
	host.sign_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if over else TextServer.AUTOWRAP_OFF
	host.sign_btn.custom_minimum_size.x = room + 36.0 if over else 120.0
	var lines := 2.0 if host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, wide - 24.0, shown(18)).y <= host.f_ui.get_height(shown(18)) * 2.2 else 3.0
	host.sentence.custom_minimum_size.y = ceilf(host.f_ui.get_height(shown(18)) * lines) + 2.0
	host.under.offset_top = minf(-1.0, host.frame.offset_bottom - 40.0)
