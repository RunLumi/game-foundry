extends RefCounted
## Builds the play screen once per language or look: title, log book, "?" and Menu; the table; one sentence; the
## six numbers; the count; Doubt, Exactly and the main button. main.gd keeps the state, fit.gd sizes the page.

const TableView = preload("res://scripts/table_view.gd")
const DieButton = preload("res://scripts/die_button.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 10
const RADIUS := 5


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var bg := ColorRect.new()
	bg.color = pal["table"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	host.planks = TextureRect.new()
	host.planks.texture = load("res://assets/table-%s.jpg" % ("day" if pal["ground"].get_luminance() > 0.4 else "dusk"))
	host.planks.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.planks.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	host.planks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.planks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host.planks)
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
	host.page.add_child(host.table_view)
	host.page.add_child(_sentence(host))
	host.face_row = _faces(host)
	host.page.add_child(host.face_row)
	host.count_row = _count(host)
	host.page.add_child(host.count_row)
	host.action_row = _actions(host)
	host.page.add_child(host.action_row)
	host.fx_layer = _layer(host, 90)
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


static func _row(gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row


static func _header(host) -> Control:
	var row := _row(6)
	host.title = Look.label(row, "This Big", host.f_title, 26, host.pal["ink"])
	host.title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.log_btn = _tool(host, "log", "Log book")
	on(host, host.log_btn, func() -> void: host.sheets.open_log())
	row.add_child(host.log_btn)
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
	var plate := PanelContainer.new()  # a calm ground for words over the planks
	plate.add_theme_stylebox_override("panel", Look.box(host.pal["ground"], RADIUS, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 1, 8, 1)))
	plate.add_child(host.sentence)
	host.sentence_row = _inset(plate)
	return host.sentence_row


## The numbers 1 to 6 as dice.
static func _faces(host) -> Control:
	var row := _row(6)
	host.face_btns.clear()
	for f in range(1, 7):
		var b := DieButton.new()
		b.value = f
		b.pal = host.pal
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(52, 52)
		dress(host, b, false)
		on(host, b, func() -> void: host.on_face(f))
		row.add_child(b)
		host.face_btns.append(b)
	return _inset(row)


## Hint, fewer, how many, more.
static func _count(host) -> Control:
	var row := _row(7)
	host.hint_btn = _tool(host, "hint", "Hint")
	on(host, host.hint_btn, func() -> void: host.on_hint())
	row.add_child(host.hint_btn)
	host.less_btn = button(host, "−", I18n.t("Fewer dice"), 72)
	on(host, host.less_btn, func() -> void: host.on_count(-1))
	row.add_child(host.less_btn)
	host.count_label = Look.label(row, "", host.f_num, 30, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	host.count_label.text_direction = Control.TEXT_DIRECTION_LTR
	host.count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.more_btn = button(host, "+", I18n.t("More dice"), 72)
	on(host, host.more_btn, func() -> void: host.on_count(1))
	row.add_child(host.more_btn)
	for b in [host.less_btn, host.more_btn]:
		b.add_theme_font_size_override("font_size", 28)
	return _inset(row)


static func _actions(host) -> Control:
	var row := _row(7)
	host.doubt_btn = button(host, I18n.t("Doubt it"), I18n.t("Doubt it"), 80)
	on(host, host.doubt_btn, func() -> void: host.on_call("doubt"))
	host.spot_btn = button(host, I18n.t("Exactly"), I18n.t("Exactly"), 80)
	on(host, host.spot_btn, func() -> void: host.on_call("spot"))
	host.go_btn = button(host, "", "", 100)
	on(host, host.go_btn, func() -> void: host.on_go())
	for b in [host.doubt_btn, host.spot_btn, host.go_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return _inset(row)


static func _tool(host, kind: String, spoken: String) -> Button:
	var b := ToolButton_.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.glow = host.pal["fish"]
	b.accessibility_name = I18n.t(spoken)
	b.custom_minimum_size = Vector2(52, 52)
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


## A block of wood: square corners, a thick outline and a printed shadow at the right and below.
static func _block(fill: Color, edge: Color, wide: int, drop: float) -> StyleBoxFlat:
	return Look.box(fill, RADIUS, edge, wide, Color(edge, 0.9 if drop > 0.0 else 0.0), 0 if drop <= 0.0 else 1, Vector2(drop, drop), Vector4(8, 6, 8, 6))


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	Look.dress(b, {"normal": _block(fill, pal["ink"], 2, 2.0), "hover": _block(fill, pal["ink"], 3, 2.0),
		"pressed": _block(pal["main"], pal["ink"], 2, 0.0), "disabled": _block(pal["ground"], pal["guide"], 1, 0.0),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
