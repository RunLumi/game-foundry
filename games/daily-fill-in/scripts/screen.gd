extends RefCounted
## Builds the play screen once per language or look: name, paper, three buttons; the page; one sentence between two
## arrows; the list of words, or what is said when the paper is finished; four tools. fit.gd sizes it.

const PageView = preload("res://scripts/page_view.gd")
const WordList = preload("res://scripts/word_list.gd")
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
	host.view = PageView.new()
	host.view.name = "PageView"
	host.view.pal = pal
	host.view.f_print = host.f_letter
	host.view.f_pen = host.f_pen
	host.view.f_digit = host.f_digit
	host.view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.page.add_child(host.view)
	host.sentence_row = _sentence(host)
	host.page.add_child(host.sentence_row)
	host.list = WordList.new()
	host.list.name = "WordList"
	host.list_row = _inset(host.list)
	host.page.add_child(host.list_row)
	host.list.build(host)
	host.end_row = _end(host)
	host.page.add_child(host.end_row)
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


static func _header(host) -> Control:
	var row := _row(6)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -5)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(names)
	host.title = Look.label(names, "Daily Fill-In", host.f_name, 25, host.pal["on_table"])
	host.title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.place = Look.label(names, "", host.f_ui_bold, 17, host.pal["soft_table"])
	for l in [host.title, host.place]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
	host.papers_btn = _tool(host, "papers", "All papers")
	on(host, host.papers_btn, func() -> void: host.sheets.open_papers())
	host.help_btn = button(host, "?", I18n.t("Help"), 50)
	host.help_btn.add_theme_font_override("font", host.f_digit)
	host.help_btn.add_theme_font_size_override("font_size", 24)
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	host.menu_btn = _tool(host, "menu", "Menu")
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	for b in [host.papers_btn, host.help_btn, host.menu_btn]:
		b.custom_minimum_size = Vector2(50, 50)
		row.add_child(b)
	return _inset(row)


## The place before, what is said, the place after.
static func _sentence(host) -> Control:
	var row := _row(4)
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	host.back_btn = _tool(host, "back", "Place before")
	on(host, host.back_btn, func() -> void: host.step(-1))
	host.on_btn = _tool(host, "on", "Next place")
	on(host, host.on_btn, func() -> void: host.step(1))
	host.sentence = Look.label(null, "", host.f_ui_bold, 18, host.pal["on_table"], HORIZONTAL_ALIGNMENT_CENTER, true)
	host.sentence.name = "Sentence"
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.clip_text = true
	host.sentence.add_theme_constant_override("line_spacing", 0)
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE
	for b in [host.back_btn, host.on_btn]:
		b.custom_minimum_size = Vector2(46, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in [host.back_btn, host.sentence, host.on_btn]:
		row.add_child(c)
	return _inset(row)


static func _end(host) -> Control:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	host.after = Look.label(v, "", host.f_ui, 18, host.pal["soft_table"], HORIZONTAL_ALIGNMENT_CENTER)
	host.next_btn = button(host, I18n.t("Next paper"), I18n.t("Next paper"), 200)
	dress(host, host.next_btn, true, 21)
	host.next_btn.custom_minimum_size.y = 60
	on(host, host.next_btn, func() -> void: host.next_paper())
	v.add_child(host.next_btn)
	return _inset(v)


static func _tools(host) -> Control:
	var row := _row(8)
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	host.hint_btn = _tool(host, "hint", "Hint")
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.rubber_btn = _tool(host, "rubber", "Rub out")
	on(host, host.rubber_btn, func() -> void: host.rub_out())
	host.undo_btn = _tool(host, "undo", "Undo")
	on(host, host.undo_btn, func() -> void: host.undo())
	host.fits_btn = _tool(host, "fits", "Only words that fit")
	on(host, host.fits_btn, func() -> void: host.toggle_fits())
	for b in [host.undo_btn, host.rubber_btn, host.fits_btn, host.hint_btn]:
		b.custom_minimum_size = Vector2(56, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return _inset(row)


static func _tool(host, kind: String, spoken: String) -> Button:
	var b := ToolButton_.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.glow = host.pal["glow"]
	b.mark = host.pal["ring"]
	b.ground = host.pal["panel"]
	b.accessibility_name = I18n.t(spoken)
	b.tooltip_text = ""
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
	b.custom_minimum_size = Vector2(w, 52)
	dress(host, b, false)
	return b


## A paper slip with a thin printed frame; a pressed one is marked yellow.
static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	var pad := Vector4(10, 5, 10, 6)
	var clear := Color(0, 0, 0, 0)
	var up := Look.box(fill, RADIUS, fill if primary else pal["guide"], 1, clear, 0, Vector2.ZERO, pad)
	up.border_width_bottom = 3
	up.border_color = fill.darkened(0.3) if primary else pal["guide"]
	var over := up.duplicate()
	over.border_color = pal["ink"] if not primary else pal["marker_edge"]
	Look.dress(b, {"normal": up, "hover": over, "pressed": Look.box(pal["marker"], RADIUS, pal["marker_edge"], 2, clear, 0, Vector2.ZERO, pad),
		"disabled": Look.box(Color(fill, 0.35), RADIUS, Color(pal["guide"], 0.6), 1, clear, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(pal["ring"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_marker"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_marker"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
