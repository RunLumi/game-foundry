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


## The game's fonts and the colours its drawn pieces use.
static func fonts(g) -> void:
	g.f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700)
	g.f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	g.f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	g.f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	fallbacks(g)
	g.look = {
		"bone": g.BONE, "bone_edge": g.BONE_EDGE, "ebony": g.EBONY, "ring": g.RING, "teal": g.TEAL, "rust": g.RUST,
		"gold": g.GOLD, "ink": g.INK, "bar": g.BAR_WOOD, "deep": g.WALNUT_DEEP, "tray": g.TRAY_WOOD, "tray_edge": Color(g.GOLD, 0.5), "on_deep": g.ON_WALNUT,
		"focus": Color("#FFF3C9"), "font": g.f_num, "help_ink": g.INK,
	}
	g.look_you = {"face": g.BONE, "pip": g.EBONY, "edge": g.BONE_EDGE, "held_ring": g.GOLD, "radius": 9}
	g.look_cpu = {"face": g.EBONY, "pip": g.BONE, "edge": g.RING, "held_ring": g.GOLD, "radius": 9}


## Fallbacks for the current language (and, for the language list, every language's own name).
## A language this device cannot draw is shown in English rather than as blanks.
static func fallbacks(g, with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([g.f_ui, g.f_ui_bold], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([g.f_ui, g.f_ui_bold], with_names)
	var chain: Array[Font] = [Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)]
	chain.append_array(g.f_ui_bold.fallbacks)
	g.f_title.fallbacks = chain


## Removes everything the last build made, ready for the next.
static func clear(g) -> void:
	# The kit binds viewport signals to controls; drop those bound to what is freed here.
	var resized: Signal = g.get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		if cb.get_bound_arguments().any(func(a: Variant) -> bool: return a is Node and is_instance_valid(a) and g.is_ancestor_of(a)):
			resized.disconnect(cb)
	for c in g.get_children():
		if c.name != "FeedbackAudio":
			g.remove_child(c)
			c.queue_free()
	g.dice = []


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


func render_dice() -> void:
	var left: Array = g.st["left"] if g.st["phase"] == "move" else []
	var mine: bool = g.st["turn"] == 0
	var fresh: bool = int(g.st["rolls"]) != g.last_rolls
	for i in 4:
		var d: DieFace = g.dice[i]
		if i < left.size():
			d.visible = true
			d.look = g.look_you if mine else g.look_cpu
			d.reduced_motion = g.reduced_motion or g.instant
			var old: Variant = d.get_meta("tumble") if d.has_meta("tumble") else null
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
				d.offset_transform_scale = Vector2.ONE
				d._spin = 0.0
			d.set_value(int(left[i]))
			d.held = mine and g.die_sel == int(left[i])
			d.disabled = not g.my_turn()
			var said: String = I18n.t("Your die: %d") if mine else I18n.t("Computer's die: %d")
			d.accessibility_name = said % int(left[i]) + (", " + I18n.t("chosen") if d.held else "")
			d.tooltip_text = d.accessibility_name
			if fresh and not g.reduced_motion and not g.instant:
				d.set_meta("tumble", d.tumble(int(left[i]), 0.5, i * 0.06))
		else:
			d.visible = false
	if fresh:
		g.last_rolls = int(g.st["rolls"])
