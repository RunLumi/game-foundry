extends RefCounted
## Builds the play screen once per language or look (DESIGN.md › Layout). From the top: a narrow strip with
## the name of the map (it opens the parish map), "?" and the menu; the land, which takes all the room that is
## left and never scrolls; a ruled line, the clerk's one sentence, and undo, hint and start again side by side
## across the width, or the way to the next map when the road is finished. Containers size everything; fit()
## only chooses font sizes.

const FieldMap = preload("res://scripts/field_map.gd")
const SignButton = preload("res://scripts/sign_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const EDGE := 12
const KEY := 52.0  # the height of every button on the play screen: 44 points on a phone 320 points wide
const GAP := 10


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = pal["ground"]
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(ground)
	host.frame = MarginContainer.new()
	host.frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		host.frame.add_theme_constant_override("margin_" + side, 0)
	host.add_child(host.frame)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	host.frame.add_child(page)
	page.add_child(_strip(host))
	host.field_map = FieldMap.new()
	host.field_map.name = "FieldMap"
	host.field_map.pal = pal
	host.field_map.font = host.f_ui_bold
	host.field_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.field_map.custom_minimum_size.y = 120
	host.field_map.clip_contents = true
	page.add_child(host.field_map)
	page.add_child(_foot(host))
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


static func _strip(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.place_btn = Button.new()
	host.place_btn.name = "PlaceButton"
	host.place_btn.custom_minimum_size = Vector2(120, KEY)
	host.place_btn.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_BEGIN
	host.place_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.place_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var plate := func(edge: int) -> StyleBoxFlat: return Look.box(host.pal["panel"], 6, host.pal["ink"], edge, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 6, 14, 6))
	Look.dress(host.place_btn, {"normal": plate.call(2), "hover": plate.call(3), "pressed": plate.call(4), "disabled": plate.call(2),
		"focus": Look.focus_ring(host.pal["ink"], 6), "ink": host.pal["ink"], "ink_disabled": host.pal["ink"]}, host.f_title, 21)
	on(host, host.place_btn, func() -> void: host.pages.open_parish())
	row.add_child(host.place_btn)
	host.help_btn = button(host, "?", I18n.t("Help"), KEY)
	host.help_btn.name = "HelpButton"
	_round(host, host.help_btn)
	font_px(host.help_btn, 24)
	on(host, host.help_btn, func() -> void: host.pages.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = icon(host, "list", "Menu", KEY)
	host.menu_btn.name = "MenuButton"
	_round(host, host.menu_btn)
	on(host, host.menu_btn, func() -> void: host.pages.open_menu())
	row.add_child(host.menu_btn)
	var m := MarginContainer.new()
	m.name = "Strip"
	m.add_theme_constant_override("margin_left", EDGE)
	m.add_theme_constant_override("margin_right", EDGE)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 2)
	m.add_child(row)
	return m


## The ruled line, the sentence, and under it the three buttons; or, when the road is finished, the way on.
static func _foot(host) -> Control:
	var m := MarginContainer.new()
	m.name = "Foot"
	m.add_theme_constant_override("margin_left", EDGE)
	m.add_theme_constant_override("margin_right", EDGE)
	m.add_theme_constant_override("margin_top", 0)
	m.add_theme_constant_override("margin_bottom", 8)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = host.pal["guide"]
	rule.custom_minimum_size.y = 2
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)
	host.status = Look.label(v, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, true)
	host.status.name = "Status"
	host.status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.status.accessibility_live = AccessibilityServer.LIVE_POLITE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	v.add_child(row)
	host.undo_btn = icon(host, "back", "Undo", 72)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	host.hint_btn = icon(host, "fingerpost", "Hint", 72)
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.next_btn = button(host, "", "", 150)
	dress(host, host.next_btn, true)
	host.next_btn.size_flags_stretch_ratio = 2.0
	host.next_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	on(host, host.next_btn, func() -> void: host.on_next())
	host.again_btn = icon(host, "bare", "Start this map again", 72)
	on(host, host.again_btn, func() -> void: host.on_again())
	for pair in [[host.undo_btn, "UndoButton"], [host.hint_btn, "HintButton"], [host.next_btn, "NextButton"], [host.again_btn, "AgainButton"]]:
		pair[0].name = pair[1]
		pair[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pair[0])
	return m


static func icon(host, kind: String, spoken: String, w: float) -> Button:
	var b := SignButton.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.faint = host.pal["guide"]
	b.glow = host.pal["hint"]
	b.accessibility_name = I18n.t(spoken)
	b.tooltip_text = ""
	b.custom_minimum_size = Vector2(w, KEY)
	dress(host, b, false)
	return b


static func _layer(host, z: int) -> Control:
	var c := Control.new()
	c.name = "PageLayer"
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


## A tab with square shoulders and a fine edge; the main one is filled with the hedge colour of the look.
static func dress(host, b: Button, primary: bool, px: int = 18, radius: int = 8) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	var shape := func(f: Color, edge: Color, wide: int) -> StyleBoxFlat: return Look.box(f, radius, edge, wide, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
	Look.dress(b, {"normal": shape.call(fill, pal["ink"], 2), "hover": shape.call(fill, pal["ink"], 3),
		"pressed": shape.call(pal["main"], pal["ink"], 3), "disabled": shape.call(pal["ground"], pal["guide"], 1),
		"focus": Look.focus_ring(pal["ink"], radius), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func _round(host, b: Button) -> void:
	dress(host, b, false, 18, int(KEY / 2.0))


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


## The name of the map takes what the two round buttons leave, and a name too long for one line at the
## smallest size goes on two (never cut off). The sentence always has the room of two lines, so that the land
## does not jump when the words change.
static func fit(host) -> void:
	if host.frame == null or host.status == null:
		return
	var wide: float = host.get_viewport_rect().size.x + host.frame.offset_right - host.frame.offset_left
	var room: float = wide - 2.0 * EDGE - 2.0 * KEY - 2.0 * 8.0 - 32.0
	var px := 21
	while px > 16 and host.f_title.get_string_size(host.place_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room:
		px -= 1
	font_px(host.place_btn, px)
	var over: bool = host.f_title.get_string_size(host.place_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room
	host.place_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if over else TextServer.AUTOWRAP_OFF
	host.place_btn.custom_minimum_size.x = room + 32.0 if over else 120.0
	var line: float = host.f_ui.get_height(shown(18))
	var lines := 2.0 if host.f_ui.get_multiline_string_size(host.status.text, HORIZONTAL_ALIGNMENT_LEFT, wide - 2.0 * EDGE, shown(18)).y <= line * 2.2 else 3.0
	host.status.custom_minimum_size.y = ceilf(line * lines) + 2.0
