extends RefCounted
## Builds the play screen once per language or look: title, score, "?" and Menu; the plates of who plays; the board; how
## hard; one sentence; hint, take back, the line a little left or right, and the main button. main.gd keeps the state, fit.gd sizes it.

const BoardView = preload("res://scripts/board_view.gd")
const PlatesView = preload("res://scripts/plates_view.gd")
const Strength = preload("res://scripts/strength.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 10
const RADIUS := 14
## Languages whose every letter Rozha One draws (checked by tests/test_locales.gd).
const POSTER := ["en", "ca", "cs", "da", "de", "es", "es_MX", "fi", "fr", "fr_CA", "hi", "hr", "hu", "id", "it", "ms", "nb", "nl", "pl", "pt", "pt_BR", "sk", "sv", "tr"]


static func poster_speaks(locale: String) -> bool:
	return locale in POSTER or locale.begins_with("en")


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
	host.plates = PlatesView.new()
	host.plates.pal = pal
	host.plates.font = host.f_ui_bold
	host.plates.num_font = host.f_num
	host.page.add_child(host.plates)
	host.board = BoardView.new()
	host.board.slid.connect(func(to: float) -> void: host.on_slide(to))
	host.board.aimed.connect(func(to: float) -> void: host.on_aim(to))
	host.page.add_child(host.board)
	host.strength = Strength.new()
	host.strength.pal = pal
	host.strength.layout_direction = Control.LAYOUT_DIRECTION_LTR
	host.strength.accessibility_name = I18n.t("Strength")
	host.strength.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.strength.value_changed.connect(func(v: float) -> void: host.on_strength(v))
	host.strength_row = _inset(host.strength)
	host.page.add_child(host.strength_row)
	host.page.add_child(_sentence(host))
	host.action_row = _actions(host)
	host.page.add_child(host.action_row)
	host.fx_layer = _layer(host, 90)
	host.sheet_layer = _layer(host, 100)


## Takes the old screen away.
static func clear(host) -> void:
	var gone: Array[Node] = []
	for c in host.get_children():
		if c.name != "FeedbackAudio" and c != host.sounds:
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


# ── rows ────────────────────────────────────────────────────────────────────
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
	host.title = Look.label(row, "Queen & Cover", Look.font("res://fonts/RozhaOne-Regular.ttf", 400), 26, host.pal["main"])
	host.title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	host.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.score_btn = _tool(host, "score", "Record")
	on(host, host.score_btn, func() -> void: host.sheets.open_score())
	row.add_child(host.score_btn)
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
	host.sentence_row = _inset(host.sentence)
	return host.sentence_row


static func _actions(host) -> Control:
	var row := _row(6)
	host.hint_btn = _tool(host, "hint", "Hint")
	on(host, host.hint_btn, func() -> void: host.on_hint())
	host.back_btn = _tool(host, "back", "Take back")
	on(host, host.back_btn, func() -> void: host.on_back())
	host.left_btn = _tool(host, "left", "Aim a little to the left")
	on(host, host.left_btn, func() -> void: host.on_turn(-1))
	host.right_btn = _tool(host, "right", "Aim a little to the right")
	on(host, host.right_btn, func() -> void: host.on_turn(1))
	host.go_btn = button(host, "", "", 90)
	host.go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	on(host, host.go_btn, func() -> void: host.on_go())
	# The board is the same in every language, so its left stays on the left where the page runs the other way.
	var turns: Array = [host.right_btn, host.left_btn] if host.is_layout_rtl() else [host.left_btn, host.right_btn]
	for b in [host.hint_btn, host.back_btn] + turns + [host.go_btn]:
		row.add_child(b)
	return _inset(row)


static func _tool(host, kind: String, spoken: String) -> Button:
	var b := ToolButton_.new()
	b.kind = kind
	b.ink = host.pal["ink"]
	b.glow = preload("res://scripts/palette.gd").GOLD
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


## A rounded plate like the enamel of the cafe's trays.
static func _panel(fill: Color, edge: Color, wide: int, drop: int) -> StyleBoxFlat:
	return Look.box(fill, RADIUS, edge, wide, Color(0.16, 0.05, 0.02, 0.28), drop, Vector2(0, drop * 0.6), Vector4(8, 5, 8, 5))


static func dress(host, b: Button, primary: bool, px: int = 18) -> void:
	var pal: Dictionary = host.pal
	var fill: Color = pal["main"] if primary else pal["panel"]
	var ink: Color = pal["on_main"] if primary else pal["ink"]
	var edge: Color = pal["main"] if primary else pal["guide"]
	Look.dress(b, {"normal": _panel(fill, edge, 1, 4), "hover": _panel(fill, pal["ink"], 2, 5),
		"pressed": _panel(pal["main"], pal["ink"], 2, 0), "disabled": _panel(pal["ground"], Color(pal["guide"], 0.6), 1, 0),
		"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": ink, "ink_disabled": pal["soft"]}, host.f_ui_bold, px)
	b.add_theme_color_override("font_pressed_color", pal["on_main"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_main"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
