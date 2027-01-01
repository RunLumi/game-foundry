extends RefCounted
## Builds the play screen once per language or look: title, board, all boards, "?" and Menu; the board itself;
## one sentence; hint, undo, clear the house and the tool switch. main.gd keeps the state, fit.gd sizes the page.

const BoardView = preload("res://scripts/board_view.gd")
const Tray = preload("res://scripts/tray.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 10
const RADIUS := 10


static func build(host) -> void:
	var pal: Dictionary = host.pal
	var bg := ColorRect.new()
	bg.color = pal["table"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	Look.texture_layer(host, Look.grain(pal["ink"], 0.04))  # the wall is not quite smooth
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
	host.page.add_child(_sentence(host))  # what the board wants is said above it, where the eye starts
	host.board_view = BoardView.new()
	host.board_view.pal = pal
	host.board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.page.add_child(host.board_view)
	host.tool_row = _tools(host)
	host.page.add_child(host.tool_row)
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


## The name of the game, under it the board, and three buttons.
static func _header(host) -> Control:
	var row := _row(6)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(names)
	host.title = Look.label(names, "Still House", host.f_title, 24, host.pal["ink"])
	host.title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.title.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.place = Look.label(names, "", host.f_ui_bold, 17, host.pal["soft"])
	host.place.autowrap_mode = TextServer.AUTOWRAP_OFF
	for l in [host.title, host.place]:
		l.clip_text = true
	host.boards_btn = _tool(host, "boards", "All boards")
	on(host, host.boards_btn, func() -> void: host.sheets.open_boards())
	row.add_child(host.boards_btn)
	host.help_btn = button(host, "?", I18n.t("Help"), 52)
	host.help_btn.add_theme_font_size_override("font_size", 24)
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
	var plate := PanelContainer.new()  # a calm ground for words
	plate.add_theme_stylebox_override("panel", Look.box(host.pal["ground"], 12, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 1, 8, 1)))
	plate.add_child(host.sentence)
	host.sentence_row = _inset(plate)
	return host.sentence_row


## Hint, undo, a bare board; beside them the tool switch, or Next board.
static func _tools(host) -> Control:
	var row := _row(7)
	host.hint_btn = _tool(host, "hint", "Hint")
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.undo_btn = _tool(host, "undo", "Undo")
	on(host, host.undo_btn, func() -> void: host.on_undo())
	host.clear_btn = _tool(host, "clear", "Clear the house")
	on(host, host.clear_btn, func() -> void: host.on_clear())
	for b in [host.hint_btn, host.undo_btn, host.clear_btn]:
		row.add_child(b)
	host.tray = Tray.new()
	host.tray.name = "ToolSwitch"
	dress(host, host.tray, false)
	host.tray.ink = host.pal["ink"]
	host.tray.plate = host.pal["glow"]
	host.tray.fill = host.pal["screen"]
	host.tray.lattice = host.pal["lattice"]
	host.tray.custom_minimum_size = Vector2(120, 52)
	host.tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(host.tray)
	host.next_btn = button(host, "", "", 120)
	dress(host, host.next_btn, true)
	host.next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	on(host, host.next_btn, func() -> void: host.on_next())
	row.add_child(host.next_btn)
	return _inset(row)


static func _tool(host, kind: String, spoken: String) -> Button:
	var b := ToolButton_.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.glow = host.pal["glow"]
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


## A label on the wall: square corners just rounded, and a shadow edge below that goes when it is pressed.
static func _pebble(fill: Color, edge: Color, wide: int, lip: int) -> StyleBoxFlat:
	var s := Look.box(fill, RADIUS, edge, wide, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 5, 10, 5 + lip - wide))
	s.border_width_bottom = lip
	return s


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	Look.dress(b, {"normal": _pebble(fill, pal["ink"], 2, 4), "hover": _pebble(fill, pal["ink"], 3, 4),
		"pressed": _pebble(pal["main"], pal["ink"], 2, 2), "disabled": _pebble(pal["ground"], pal["guide"], 1, 1),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
