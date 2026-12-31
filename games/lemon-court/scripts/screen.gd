extends RefCounted
## Builds the play screen once per language or look: the others at the table, "?" and Menu; the table; one
## sentence; the player's tiles; four buttons. main.gd keeps the state, fit.gd sizes the page.

const TableView = preload("res://scripts/table_view.gd")
const RackView = preload("res://scripts/rack_view.gd")
const Hand = preload("res://scripts/hand.gd")
const Chip = preload("res://scripts/chip.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 10
const RADIUS := 14


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var bg := ColorRect.new()
	bg.color = pal["table"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	host.stone = TextureRect.new()
	host.stone.texture = load("res://assets/table-%s.jpg" % ("day" if pal["ground"].get_luminance() > 0.4 else "dusk"))
	host.stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	host.stone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host.stone)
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
	host.header_row = _header(host)
	host.page.add_child(host.header_row)
	host.table_view = TableView.new()
	host.table_view.pal = pal
	host.table_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.table_view.tapped.connect(host.on_table)
	host.page.add_child(host.table_view)
	host.page.add_child(_sentence(host))
	host.rack = RackView.new()
	host.rack.pal = pal
	host.rack.picked.connect(host.on_pick)
	host.rack.emptied.connect(host.on_rack)
	host.rack_row = _inset(host.rack)
	host.page.add_child(host.rack_row)
	for v in [host.table_view, host.rack]:
		v.lifted.connect(host.on_lift)
		v.carried.connect(func(at: Vector2) -> void: host.hand.carry(at))
		v.dropped.connect(host.on_drop)
	host.page.add_child(_actions(host))
	host.fx_layer = _layer(host, 90)
	host.hand = Hand.new()
	host.hand.pal = pal
	host.hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.hand.visible = false
	host.fx_layer.add_child(host.hand)
	host.sheet_layer = _layer(host, 100)


## Takes the old screen away.
static func clear(host) -> void:
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls and those connections outlive them.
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


static func _inset(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", INSET)
	m.add_theme_constant_override("margin_right", INSET)
	m.add_child(c)
	return m


static func _header(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	host.chips.clear()
	for w in host.who:
		var c := Chip.new()
		c.who = w
		c.pal = host.pal
		c.custom_minimum_size = Vector2(80, 52)
		dress(host, c, false)
		on(host, c, func() -> void: host.sheets.open_menu())
		row.add_child(c)
		host.chips.append(c)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	host.help_btn = button(host, "?", I18n.t("Help"), 52)
	host.help_btn.add_theme_font_size_override("font_size", 22)
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = button(host, I18n.t("Menu"), I18n.t("Menu"), 60)
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	row.add_child(host.menu_btn)
	return _inset(row)


static func _sentence(host) -> Control:
	host.sentence = Look.label(null, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, true)
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.clip_text = true
	host.sentence.add_theme_constant_override("line_spacing", 0)  # fit.gd reserves exactly its lines
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE
	var plate := PanelContainer.new()  # a calm ground for words over the stone
	plate.add_theme_stylebox_override("panel", Look.box(host.pal["ground"], RADIUS, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 1, 8, 1)))
	plate.add_child(host.sentence)
	host.sentence_row = _inset(plate)
	return host.sentence_row


static func _actions(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	host.sort_btn = _tool(host, "sort", "Sort", 60)
	host.undo_btn = _tool(host, "undo", "Undo", 52)
	host.hint_btn = _tool(host, "hint", "Hint", 52)
	on(host, host.sort_btn, func() -> void: host.on_sort())
	on(host, host.undo_btn, func() -> void: host.on_undo())
	on(host, host.hint_btn, func() -> void: host.on_hint())
	for b in [host.sort_btn, host.undo_btn, host.hint_btn]:
		row.add_child(b)
	host.go_btn = button(host, "", "", 120)
	host.go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	on(host, host.go_btn, func() -> void: host.on_go())
	row.add_child(host.go_btn)
	host.action_row = _inset(row)
	return host.action_row


static func _tool(host, kind: String, spoken: String, w: float) -> Button:
	var b := ToolButton_.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.glow = host.pal["lemon"]
	b.count_font = host.f_num
	b.accessibility_name = I18n.t(spoken)
	b.custom_minimum_size = Vector2(w, 52)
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
	b.custom_minimum_size = Vector2(w, 52)  # 44 points on a phone 320 points wide
	dress(host, b, false)
	return b


static func _glazed(fill: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var s := Look.box(fill, RADIUS, edge, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 6, 10, 6))
	s.border_width_bottom = lip
	return s


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var edge: Color = pal["main"].darkened(0.35) if primary else pal["guide"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	Look.dress(b, {"normal": _glazed(fill, edge, 4), "hover": _glazed(fill, pal["ink"], 4),
		"pressed": _glazed(pal["main"], pal["ink"], 1), "disabled": _glazed(pal["ground"], pal["guide"], 1),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
