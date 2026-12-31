extends RefCounted
## Builds the play screen once per language or look: name of the picture, board, one sentence, five
## drawer fronts, the open drawer and the buttons. main.gd keeps the state, fit.gd sizes the page.

const Board = preload("res://scripts/board.gd")
const Drawer = preload("res://scripts/drawer.gd")
const Hand = preload("res://scripts/hand.gd")
const Tab = preload("res://scripts/tab.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 12
const TITLE_LEADING := -5  # two lines of a long title stay beside the buttons
const RADIUS := 7  # squared off, like the front of a drawer
const TAB_NAMES := ["Rim pieces", "Figures", "Light pieces", "Middling pieces", "Dark pieces"]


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
	host.header_row = _header(host)
	host.page.add_child(host.header_row)
	host.board = Board.new()
	host.board.pal = pal
	host.board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.board.tapped.connect(host.on_board)
	host.page.add_child(host.board)
	host.page.add_child(_sentence(host))
	host.page.add_child(_tabs(host))
	host.drawer = Drawer.new()
	host.drawer.pal = pal
	host.drawer.picked.connect(host.on_pick)
	host.drawer.lifted.connect(host.on_lift)
	host.drawer.carried.connect(func(at: Vector2) -> void: host.hand.carry(at))
	host.drawer.dropped.connect(host.on_drop)
	host.drawer.put_back.connect(host.on_put_back)
	host.drawer_row = _inset(host.drawer)
	host.page.add_child(host.drawer_row)
	host.page.add_child(_actions(host))
	host.fx_layer = _layer(host, 90)
	host.hand = Hand.new()
	host.hand.pal = pal
	host.hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.hand.visible = false
	host.fx_layer.add_child(host.hand)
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
	host.title_label = Look.label(row, "Whimwood", host.f_title, 24, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, true)
	host.title_label.clip_text = true
	host.title_label.custom_minimum_size.y = 52
	host.title_label.add_theme_constant_override("line_spacing", TITLE_LEADING)
	host.title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.help_btn = button(host, "?", I18n.t("Help"), 52)
	host.help_btn.add_theme_font_size_override("font_size", 22)
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = button(host, I18n.t("Menu"), I18n.t("Menu"), 72)
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	row.add_child(host.menu_btn)
	return _inset(row)


static func _sentence(host) -> Control:
	host.sentence = Look.label(null, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, true)
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.clip_text = true
	host.sentence.add_theme_constant_override("line_spacing", 0)  # fit.gd reserves exactly its lines
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE
	host.sentence_row = _inset(host.sentence)
	return host.sentence_row


static func _tabs(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	host.tabs.clear()
	for i in TAB_NAMES.size():
		var t := Tab.new()
		t.kind = i
		t.pal = host.pal
		t.custom_minimum_size = Vector2(52, 52)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		on(host, t, host.open_drawer.bind(i))
		row.add_child(t)
		host.tabs.append(t)
	host.tab_row = _inset(row)
	return host.tab_row


static func _actions(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.hint_btn = button(host, I18n.t("Hint"), I18n.t("Hint"), 60)
	host.picture_btn = button(host, I18n.t("Picture"), I18n.t("Picture"), 60)
	host.shelf_btn = button(host, I18n.t("Shelf"), I18n.t("Shelf"), 60)
	host.next_btn = button(host, I18n.t("Next picture"), I18n.t("Next picture"), 60)
	on(host, host.hint_btn, func() -> void: host.on_hint())
	on(host, host.picture_btn, func() -> void: host.on_picture())
	on(host, host.shelf_btn, func() -> void: host.sheets.open_shelf())
	on(host, host.next_btn, func() -> void: host.on_next())
	for b in [host.hint_btn, host.picture_btn, host.shelf_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	# After the last piece Next picture stands above the others, as wide as the page.
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.add_child(host.next_btn)
	rows.add_child(row)
	host.action_row = _inset(rows)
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


static func _front(fill: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var s := Look.box(fill, RADIUS, edge, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 6, 10, 6))
	s.border_width_bottom = lip
	return s


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["leaf"] if primary else pal["panel"]
	var edge: Color = pal["leaf"].darkened(0.35) if primary else pal["soft"]
	var ink: Color = pal["on_leaf"] if primary else pal["ink"]
	Look.dress(b, {"normal": _front(fill, edge, 3), "hover": _front(fill, pal["ink"], 3),
		"pressed": _front(pal["leaf"], pal["ink"], 1), "disabled": _front(pal["ground"], pal["guide"], 1),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
