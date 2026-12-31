extends RefCounted
## Builds the play screen once per language or look: sky, header, the boardwalk with its crowd, the
## table, one sentence and the buttons. Nothing here changes the game; main.gd keeps the state and
## fit.gd sizes the page.

const TableView = preload("res://scripts/table_view.gd")
const Crowd = preload("res://scripts/crowd.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 14
const RADIUS := 23  # this game's buttons are round-ended, like a painted sign, with a thick lower edge


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	host.scroll = ScrollContainer.new()
	host.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	host.add_child(host.scroll)
	host.margin = MarginContainer.new()
	host.margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		host.margin.add_theme_constant_override("margin_" + side, 0)
	host.scroll.add_child(host.margin)
	host.page = VBoxContainer.new()
	host.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.margin.add_child(host.page)
	host.scroll.resized.connect(host._fit_page)
	host.page.add_child(_header(host))
	host.crowd = Crowd.new()
	host.crowd.pal = pal
	host.page.add_child(host.crowd)
	host.view = TableView.new()
	host.view.plain = pal
	host.view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.view.touched.connect(host.render)
	host.page.add_child(host.view)
	host.page.add_child(_sentence(host))
	host.page.add_child(_actions(host))
	host.fx_layer = _layer(host, 90)
	host.sheet_layer = _layer(host, 100)


static func _inset(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", INSET)
	m.add_theme_constant_override("margin_right", INSET)
	m.add_child(c)
	return m


static func _header(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.title_label = Look.label(row, "Puffin Pier", host.f_title, 24, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	host.title_label.clip_text = true
	host.title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.help_btn = button(host, "?", I18n.t("Help"), 52)
	host.help_btn.add_theme_font_override("font", host.f_title)
	host.help_btn.add_theme_font_size_override("font_size", 22)
	host.help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = button(host, I18n.t("Menu"), I18n.t("Menu"), 80)
	host.menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	row.add_child(host.menu_btn)
	return _inset(row)


static func _sentence(host) -> Control:
	host.sentence = Look.label(null, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, true)
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.clip_text = true
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE  # goals and results are read out
	host.sentence_row = _inset(host.sentence)
	return host.sentence_row


static func _actions(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.again_btn = button(host, I18n.t("Replay"), I18n.t("Replay"), 60)
	host.pier_btn = button(host, I18n.t("Pier"), I18n.t("Pier"), 60)
	host.next_btn = button(host, I18n.t("Next table"), I18n.t("Next table"), 60)
	on(host, host.again_btn, func() -> void: host.on_replay())
	on(host, host.pier_btn, func() -> void: host.sheets.open_pier())
	on(host, host.next_btn, func() -> void: host.on_next())
	for b in [host.again_btn, host.pier_btn, host.next_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	host.action_row = _inset(row)
	return host.action_row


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
	b.custom_minimum_size = Vector2(w, 52)  # 44 points on a phone 320 points wide
	dress(host, b, false)
	return b


## The one action of the moment is a filled button; the others stay quiet.
static func set_primary(host, b: Button, on_: bool) -> void:
	dress(host, b, on_)


static func _sign(fill: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var s := Look.box(fill, RADIUS, edge, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 6, 12, 6))
	s.border_width_bottom = lip
	return s


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["leaf"] if primary else pal["panel"]
	var edge: Color = pal["leaf"].darkened(0.35) if primary else pal["soft"]
	var ink: Color = pal["on_leaf"] if primary else pal["ink"]
	Look.dress(b, {"normal": _sign(fill, edge, 4), "hover": _sign(fill, pal["ink"], 4),
		"pressed": _sign(pal["leaf"], pal["ink"], 2), "disabled": _sign(pal["ground"], pal["guide"], 2),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": Color(pal["soft"], 0.8)}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
