extends RefCounted
## Builds the play screen once per language or look (DESIGN.md › Layout). The land fills the screen: the map that
## is played, and paler country round it (country.gd). Over the country at the top lie only a scale bar that fills
## as fields are called at, and "?". At the lower edge stands the title block of a survey map: the clerk's one
## sentence, then the name of the map (it opens all field maps) beside one ruler of three tools, or beside the way
## to the next map when the road is finished. Containers size everything; fit() only chooses font sizes.

const Country = preload("res://scripts/country.gd")
const ScaleBar = preload("res://scripts/scale_bar.gd")
const FieldMap = preload("res://scripts/field_map.gd")
const SignButton = preload("res://scripts/sign_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const EDGE := 12
const KEY := 52.0  # the height of every button on the play screen: 44 points on a phone 320 points wide
const GAP := 6
const NEXT_WIDE := 124.0
const NEXT_WIDEST := 150.0
const PLATE_IN := 4.0  # free at each side of the name on its plate


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = pal["ground"]
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(ground)
	host.country = Country.new()
	host.country.name = "Country"
	host.country.pal = pal
	host.country.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.country.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(host.country)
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
	row.add_theme_constant_override("separation", 12)
	host.scale_bar = ScaleBar.new()
	host.scale_bar.name = "ScaleBar"
	host.scale_bar.pal = host.pal
	host.scale_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.scale_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(host.scale_bar)
	host.help_btn = button(host, "?", I18n.t("Help"), KEY)
	host.help_btn.name = "HelpButton"
	_round(host, host.help_btn)
	font_px(host.help_btn, 24)
	on(host, host.help_btn, func() -> void: host.pages.open_help())
	row.add_child(host.help_btn)
	return _inset(row, "Strip", 4, 2)


static func _inset(child: Control, node_name: String, top: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.name = node_name
	for side in [["left", EDGE], ["right", EDGE], ["top", top], ["bottom", bottom]]:
		m.add_theme_constant_override("margin_" + side[0], side[1])
	m.add_child(child)
	return m


## The title block: a sheet of paper under a double rule, with the sentence, the name and the tools.
static func _foot(host) -> Control:
	var block := PanelContainer.new()
	block.name = "Foot"
	var paper := Look.box(host.pal["panel"], 0, host.pal["ink"], 0)
	paper.border_width_top = 3
	paper.set_content_margin_all(0)
	paper.content_margin_top = 6
	block.add_theme_stylebox_override("panel", paper)
	block.item_rect_changed.connect(survey.bind(host))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	block.add_child(v)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = host.pal["ink"]
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 3)
	v.add_child(_inset(inside, "TitleBlock", 0, 8))
	host.status = Look.label(inside, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, true)
	host.status.name = "Status"
	host.status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.status.accessibility_live = AccessibilityServer.LIVE_POLITE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	inside.add_child(row)
	row.add_child(_plate(host))
	row.add_child(_ruler(host))
	host.next_btn = button(host, "", "", NEXT_WIDE)
	host.next_btn.name = "NextButton"
	dress(host, host.next_btn, true)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var tab := host.next_btn.get_theme_stylebox(st) as StyleBoxFlat
		tab.content_margin_left = 5
		tab.content_margin_right = 5
	host.next_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	on(host, host.next_btn, func() -> void: host.on_next())
	row.add_child(host.next_btn)
	return block


## The name of the map, lettered as on a map sheet; it opens the page of all field maps.
static func _plate(host) -> Button:
	host.place_btn = Button.new()
	host.place_btn.name = "PlaceButton"
	host.place_btn.custom_minimum_size = Vector2(120, KEY)
	host.place_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.place_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.place_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := func(edge: int) -> StyleBoxFlat: return Look.box(host.pal["ground"], 0, host.pal["ink"], edge, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(PLATE_IN, 4, PLATE_IN, 4))
	Look.dress(host.place_btn, {"normal": plate.call(1), "hover": plate.call(2), "pressed": plate.call(4), "disabled": plate.call(1),
		"focus": Look.focus_ring(host.pal["ink"], 0), "ink": host.pal["ink"], "ink_disabled": host.pal["ink"]}, host.f_title, 21)
	on(host, host.place_btn, func() -> void: host.pages.open_parish())
	return host.place_btn


## Undo, hint and start again as the three lengths of one ruler.
static func _ruler(host) -> Control:
	var row := HBoxContainer.new()
	row.name = "Ruler"
	row.add_theme_constant_override("separation", 0)
	host.undo_btn = icon(host, "back", "Undo", KEY)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	host.hint_btn = icon(host, "fingerpost", "Hint", KEY)
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.again_btn = icon(host, "bare", "Start this map again", KEY)
	on(host, host.again_btn, func() -> void: host.on_again())
	var tools: Array = [[host.undo_btn, "UndoButton"], [host.hint_btn, "HintButton"], [host.again_btn, "AgainButton"]]
	for k in 3:
		var b: Button = tools[k][0]
		b.name = tools[k][1]
		for st in ["normal", "hover", "pressed", "disabled"]:
			var part := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
			part.set_corner_radius_all(0)
			part.set_border_width_all(2)
			part.border_color = host.pal["ink"]
			if k == 1:  # its neighbours have the line between them
				part.border_width_left = 0
				part.border_width_right = 0
			b.add_theme_stylebox_override(st, part)
		b.add_theme_stylebox_override("focus", Look.focus_ring(host.pal["ink"], 0))
		row.add_child(b)
	return row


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


## The name of the map takes what the ruler, or the way on, leaves beside it; a name too long for one line at the
## smallest size goes on two (never cut off). The sentence always has the room of two lines, so that the land
## does not jump when the words change.
static func fit(host) -> void:
	if host.frame == null or host.status == null:
		return
	var wide: float = host.get_viewport_rect().size.x + host.frame.offset_right - host.frame.offset_left
	# The way on: a long word ("Folgende") is set smaller, and where that is not enough the button is wider.
	var on_wide := NEXT_WIDE
	var on_px := 18
	while on_px > 16 and not _words_fit(host.f_ui_bold, host.next_btn.text, shown(on_px), on_wide - 16.0):
		on_px -= 1
	if not _words_fit(host.f_ui_bold, host.next_btn.text, shown(on_px), on_wide - 16.0):
		on_wide = NEXT_WIDEST
	font_px(host.next_btn, on_px)
	host.next_btn.custom_minimum_size.x = on_wide
	var beside: float = KEY + GAP + on_wide if host.done else 3.0 * KEY
	var room: float = wide - 2.0 * EDGE - GAP - beside - 2.0 * PLATE_IN
	var px := 21
	while px > 16 and host.f_title.get_string_size(host.place_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room:
		px -= 1
	font_px(host.place_btn, px)
	var over: bool = host.f_title.get_string_size(host.place_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room
	host.place_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if over else TextServer.AUTOWRAP_OFF
	var line: float = host.f_ui.get_height(shown(18))
	var lines := 2.0 if host.f_ui.get_multiline_string_size(host.status.text, HORIZONTAL_ALIGNMENT_LEFT, wide - 2.0 * EDGE, shown(18)).y <= line * 2.2 else 3.0
	host.status.custom_minimum_size.y = ceilf(line * lines) + 2.0


static func _words_fit(font: Font, words: String, px: int, room: float) -> bool:
	return font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, room, px).y <= KEY - 2.0 and Array(words.split(" ", false)).all(
		func(w: String) -> bool: return font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room)


## Tells the country where the played map lies now.
static func survey(host) -> void:
	var m = host.field_map
	if m == null or m.board == null or not m.is_inside_tree():
		return
	var land: Rect2 = Rect2(m.global_position + m.origin, Vector2(m.board.w, m.board.h) * m.cell).grow(m.cell * m.RIM)
	var foot: Control = host.frame.find_child("Foot", true, false)
	var strip: Control = host.frame.find_child("Strip", true, false)
	host.country.show_round(land, strip.get_global_rect().end.y, foot.global_position.y, host.index / 30, host.index)
