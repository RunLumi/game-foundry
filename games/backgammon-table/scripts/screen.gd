extends RefCounted
## Backgammon Table's one screen: builds the header, the board's frame, the status line and the
## row with the dice and the two round keys, and fits them to the window. The host (main.gd)
## owns the controls and all state.

const Look = preload("res://scripts/kit/skin.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const Board = preload("res://scripts/board.gd")
const Signs = preload("res://scripts/signs.gd")
const I18n = preload("res://scripts/i18n.gd")

var g = null


func _init(host) -> void:
	g = host


func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 4, 8, 4)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(none, 22, g.ON_WALNUT.darkened(0.25), 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(g.BAR_WOOD, 22, g.ON_WALNUT, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(g.GOLD, 22, g.GOLD_EDGE, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(none, 22, g.ON_WALNUT.darkened(0.6), 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(g.GOLD, 22), "ink": g.ON_WALNUT, "ink_disabled": g.ON_WALNUT.darkened(0.45)}, g.f_ui_bold, 18)
	return b


func build() -> void:
	var bg := ColorRect.new()
	bg.color = g.WALNUT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(bg)
	Look.texture_layer(g, Look.grain(g.WALNUT_DEEP, 0.16, 128, 41))
	g.scroll = ScrollContainer.new()
	g.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.add_child(g.scroll)
	g.margin = MarginContainer.new()
	g.margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.margin.add_theme_constant_override("margin_left", 8)
	g.margin.add_theme_constant_override("margin_right", 8)
	g.margin.add_theme_constant_override("margin_top", 4)
	g.margin.add_theme_constant_override("margin_bottom", 4)
	g.scroll.add_child(g.margin)
	g.page = VBoxContainer.new()
	g.page.add_theme_constant_override("separation", 3)
	g.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.margin.add_child(g.page)
	SafeArea.attach(g.scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	g.page.add_child(row)
	var title := Look.label(row, "Backgammon Table", g.f_title, 24, g.ON_WALNUT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Backgammon Table"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.help_btn = _ghost("?", I18n.t("Help"), 44)
	g.help_btn.add_theme_font_override("font", g.f_title)
	g.help_btn.add_theme_font_size_override("font_size", 24)
	g.help_btn.pressed.connect(func() -> void:
		g.motion.press(g.help_btn)
		g.sheets.open_help())
	row.add_child(g.help_btn)
	g.menu_btn = _ghost("", I18n.t("Menu"), 48)
	Signs.on(g.menu_btn, "menu", g.ON_WALNUT)
	g.menu_btn.pressed.connect(func() -> void:
		g.motion.press(g.menu_btn)
		g.sheets.open_menu())
	row.add_child(g.menu_btn)
	g.board.root = Control.new()
	g.board.root.custom_minimum_size = Vector2(0, 12.0 * Board.MIN_ROW)
	g.board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.page.add_child(g.board.root)
	g.board.build()
	g.board.root.resized.connect(g.board.place_all)
	g.status = Look.label(g.page, "", g.f_ui_bold, 18, g.ON_WALNUT, HORIZONTAL_ALIGNMENT_CENTER, true)
	g.status.custom_minimum_size.y = 24
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	g.page.add_child(actions)
	g.dice_box = Control.new()
	g.dice_box.custom_minimum_size = Vector2(4 * 44 + 3 * 2, 48)
	g.dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(g.dice_box)
	for i in 4:
		var d := DieFace.new()
		d.setup(1, g.look_you)
		d.name = "Die%d" % (i + 1)
		d.custom_minimum_size = Vector2(44, 44)
		d.size = Vector2(44, 44)
		d.position = Vector2(i * 46, 2)
		d.visible = false
		d.pressed.connect(g.tap_die.bind(i))
		g.dice_box.add_child(d)
		g.dice.append(d)
	g.undo_btn = _ghost("", I18n.t("Undo"), 60)
	Signs.on(g.undo_btn, "undo", g.ON_WALNUT)
	g.undo_btn.pressed.connect(func() -> void:
		g.motion.press(g.undo_btn)
		g.undo())
	actions.add_child(g.undo_btn)
	g.hint_btn = _ghost("", I18n.t("Hint"), 60)
	Signs.on(g.hint_btn, "hint", g.ON_WALNUT)
	g.hint_btn.pressed.connect(func() -> void:
		g.motion.press(g.hint_btn)
		g.hint())
	actions.add_child(g.hint_btn)
	g.scroll.resized.connect(fit)
	g.fx_layer = _layer()
	g.fx_layer.z_index = 90
	g.sheet_layer = _layer()
	g.sheet_layer.z_index = 100


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(c)
	return c


func fit() -> void:
	if g.scroll == null or g.margin == null:
		return
	g.margin.custom_minimum_size.y = maxf(0.0, g.scroll.size.y)
	var side := maxf(8.0, (g.scroll.size.x - g.MAX_WIDTH) / 2.0)
	g.margin.add_theme_constant_override("margin_left", int(side))
	g.margin.add_theme_constant_override("margin_right", int(side))
	var big: bool = g.scroll.size.x >= 400.0
	for d in g.dice:
		(d as Control).custom_minimum_size = Vector2(52, 52) if big else Vector2(44, 44)
		(d as Control).size = (d as Control).custom_minimum_size
		(d as Control).position = Vector2(g.dice.find(d) * (54 if big else 46), 0 if big else 2)
	g.dice_box.custom_minimum_size = Vector2(4 * 52 + 3 * 2, 52) if big else Vector2(4 * 44 + 3 * 2, 48)
