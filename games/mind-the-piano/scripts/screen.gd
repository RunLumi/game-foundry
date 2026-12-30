extends RefCounted
## Builds the play screen once per language or look: ground, the header, the strip of music, the room,
## the sentence (two lines reserved) and the actions. Nothing here changes the game; main.gd keeps
## the state and fit.gd sizes the page.

const Board = preload("res://scripts/board.gd")
const Stave = preload("res://scripts/stave.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 14  # the side room of every row but the board, which takes the full width
const RADIUS := 6  # this game's buttons: nearly square, with a thin second line, like a plan's title block


## Builds the whole screen into `host` (main.gd), and stores each part on it.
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
	host.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # a bar would take width from the board
	host.add_child(host.scroll)
	host.margin = MarginContainer.new()
	host.margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		host.margin.add_theme_constant_override("margin_" + side, 0)
	host.scroll.add_child(host.margin)
	host.page = VBoxContainer.new()
	host.page.add_theme_constant_override("separation", 8)
	host.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.margin.add_child(host.page)
	host.scroll.resized.connect(host._fit_page)
	host.page.add_child(_header(host))
	host.page.add_child(_stave(host))
	host.board = Board.new()
	host.board.setup(pal)
	host.board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.board.z_index = 1  # the piano rolls out over the rows beside the room
	host.board.tapped.connect(host.tap_piece)
	host.board.place_tapped.connect(host.tap_place)
	host.board.floor_tapped.connect(host.tap_floor)
	host.board.dropped.connect(host.drop)
	host.page.add_child(host.board)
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
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(titles)
	host.title_label = Look.label(titles, "Mind the Piano", host.f_title, 28, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	host.title_label.clip_text = true
	host.help_btn = button(host, "?", I18n.t("Help"), 46)
	host.help_btn.add_theme_font_override("font", host.f_title)
	host.help_btn.add_theme_font_size_override("font_size", 24)
	host.help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = button(host, I18n.t("Menu"), I18n.t("Menu"), 76)
	host.menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	row.add_child(host.menu_btn)
	return _inset(row)


static func _sentence(host) -> Control:
	var box := VBoxContainer.new()
	host.sentence = Look.label(box, "", host.f_ui, 18, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, true)
	host.sentence.custom_minimum_size = Vector2(0, 52)
	host.sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sentence.clip_text = true
	host.sentence.accessibility_live = AccessibilityServer.LIVE_POLITE  # hints, refusals and results are read out
	host.sentence_row = _inset(box)
	return host.sentence_row


static func _actions(host) -> Control:
	var row := HFlowContainer.new()  # a long word in Larger text wraps to a second row
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 8)
	host.undo_btn = button(host, I18n.t("Undo"), I18n.t("Undo"), 60)
	host.hint_btn = button(host, I18n.t("Hint"), I18n.t("Hint"), 60)
	host.next_btn = button(host, I18n.t("Next"), I18n.t("Next"), 60)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	on(host, host.hint_btn, func() -> void: host.on_hint())
	on(host, host.next_btn, func() -> void: host.on_next())
	for b in [host.undo_btn, host.hint_btn, host.next_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	host.action_row = _inset(row)
	return host.action_row


## The strip of sheet music: this room's phrase, printed when the piano is out.
static func _stave(host) -> Control:
	host.stave = Stave.new()
	host.stave.pal = host.pal
	host.stave.music_font = host.f_music
	host.stave.custom_minimum_size = Vector2(0, 74)
	host.stave_row = _inset(host.stave)
	return host.stave_row


static func _layer(host, z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	host.add_child(c)
	return c


## A button in the house style: a plan's label, with a thin inner line.
static func button(host, text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 46)
	dress(host, b, false)
	return b


## The one action of the moment (Next) is a filled leaf button; the others stay quiet.
static func set_primary(host, b: Button, on_: bool) -> void:
	dress(host, b, on_)


static func dress(host, b: Button, primary: bool) -> void:
	var pal: Dictionary = host.pal
	var pad := Vector4(8, 6, 8, 6)
	var none := Color(0, 0, 0, 0)
	if primary:
		Look.dress(b, {"normal": Look.box(pal["leaf"], RADIUS, pal["leaf"], 2, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(pal["leaf"].lightened(0.08), RADIUS, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(pal["leaf"].darkened(0.12), RADIUS, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"disabled": Look.box(pal["panel"], RADIUS, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": pal["on_leaf"], "ink_disabled": Color(pal["soft"], 0.75)}, host.f_ui_bold, 18)
		b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
		b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])
	else:
		Look.dress(b, {"normal": Look.box(pal["panel"], RADIUS, pal["soft"], 2, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(pal["ground"], RADIUS, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(pal["leaf"], RADIUS, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"disabled": Look.box(pal["ground"], RADIUS, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(pal["ink"], RADIUS), "ink": pal["ink"], "ink_disabled": Color(pal["soft"], 0.75)}, host.f_ui_bold, 18)
		b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
		b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])
	trim(b, primary, pal)


## The thin line inside a button, 4 px from its edge.
static func trim(b: Button, primary: bool, pal: Dictionary) -> void:
	for old in b.get_children():
		if old is Trim:
			old.queue_free()
	var s := Trim.new()
	s.color = Color(pal["on_leaf"], 0.55) if primary else Color(pal["soft"], 0.45)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(s)


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())


## The thin line inside a button.
class Trim extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.set_border_width_all(1)
		box.set_corner_radius_all(RADIUS - 3)
		box.border_color = color
		draw_style_box(box, Rect2(Vector2(4, 4), size - Vector2(8, 8)))
