extends RefCounted
## Builds the play screen once per language or look: ground, one column header, their pocket, the
## board full width, my pocket, the sentence (two lines reserved), the actions, the turning chooser
## (in their place while a turn is asked) and the knot's "Play Mabel" row. Nothing here changes the
## game; main.gd keeps the state and fit.gd sizes the page.

const Board = preload("res://scripts/board.gd")
const Pocket = preload("res://scripts/pocket.gd")
const PieceArt = preload("res://scripts/piece_art.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 14  # the side room of every row but the board, which takes the full width
const RADIUS := 12  # this game's buttons: rounded rectangles with a stitched inner line
const FACE_PX := 72.0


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
	host.their_pocket = Pocket.new()
	host.their_pocket.setup(host, 1)
	host.their_pocket.picked.connect(host.pick_pocket.bind(1))
	host.page.add_child(_inset(host.their_pocket))
	host.board = Board.new()
	host.board.setup(host, pal)
	host.board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.board.tapped.connect(host.tap_point)
	host.board.dragged_from.connect(host.drag_from)
	host.board.dropped.connect(host.drop_at)
	host.page.add_child(host.board)
	host.my_pocket = Pocket.new()
	host.my_pocket.setup(host, 0)
	host.my_pocket.picked.connect(host.pick_pocket.bind(0))
	host.page.add_child(_inset(host.my_pocket))
	host.page.add_child(_sentence(host))
	host.page.add_child(_actions(host))
	host.page.add_child(_chooser(host))
	host.page.add_child(_play_row(host))
	host.sentence_row.visible = true
	host.chooser.visible = false
	host.play_row.visible = false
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
	host.title_label = Look.label(titles, "Turncoat Shogi", host.f_title, 28, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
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
	host.sentence_row = _inset(box)
	return host.sentence_row


static func _actions(host) -> Control:
	var row := HFlowContainer.new()  # a long word in Larger text wraps to a second row
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 8)
	host.undo_btn = button(host, I18n.t("Undo"), I18n.t("Undo"), 60)
	host.mid_btn = button(host, I18n.t("Hint"), I18n.t("Hint"), 60)
	host.last_btn = button(host, I18n.t("New game"), I18n.t("New game"), 60)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	on(host, host.mid_btn, func() -> void: host.on_mid())
	on(host, host.last_btn, func() -> void: host.on_last())
	for b in [host.undo_btn, host.mid_btn, host.last_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	host.action_row = _inset(row)
	return host.action_row


## The turning chooser: two large faces, "Turn over" and "Keep". It takes the sentence's place.
static func _chooser(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	host.turn_btn = _face_button(host, I18n.t("Turn over"), true)
	host.keep_btn = _face_button(host, I18n.t("Keep"), false)
	host.turn_btn.pressed.connect(func() -> void: host.choose_turn(true))
	host.keep_btn.pressed.connect(func() -> void: host.choose_turn(false))
	row.add_child(host.turn_btn)
	row.add_child(host.keep_btn)
	host.chooser = _inset(row)
	return host.chooser


static func _face_button(host, text: String, turned: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(148, 0)
	b.accessibility_name = text
	b.focus_mode = Control.FOCUS_ALL
	dress(host, b, false)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	var face := Face.new()
	face.host = host
	face.turned = turned
	face.custom_minimum_size = Vector2(FACE_PX, 0)
	face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.offset_top = 6.0
	col.offset_bottom = -6.0
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	var label := Look.label(col, text, host.f_ui_bold, 16, host.pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, false)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if turned:
		host.turn_face = face
	else:
		host.keep_face = face
	return b


static func _play_row(host) -> Control:
	host.play_btn = button(host, I18n.t("Play Mabel"), I18n.t("Play Mabel"), 60)
	host.play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_primary(host, host.play_btn, true)
	on(host, host.play_btn, func() -> void: host.play_mabel())
	host.play_row = _inset(host.play_btn)
	return host.play_row


static func _layer(host, z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	host.add_child(c)
	return c


## A button in the house style: a rounded rectangle with a stitched inner line.
static func button(host, text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 46)
	dress(host, b, false)
	return b


## The one action of the moment (Next, Result, Play Mabel) is a filled leaf button; the others stay quiet.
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
	stitch(b, primary, pal)


## The stitched inner line of a button: a dashed rounded-rectangle inset 4 px inside the button.
static func stitch(b: Button, primary: bool, pal: Dictionary) -> void:
	for old in b.get_children():
		if old is Stitch:
			old.queue_free()
	var s := Stitch.new()
	s.color = Color(pal["on_leaf"], 0.7) if primary else Color(pal["soft"], 0.8)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(s)


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())


## Sets the two faces of the chooser: the piece at `from` as it is, and turned over.
static func set_chooser(host, v: int) -> void:
	host.keep_face.show_piece(v)
	host.turn_face.show_piece(v)


## A coat drawn with piece_art.gd, large enough to read: the chooser's faces.
class Face extends Control:
	var host = null
	var turned := false
	var v := 0

	func show_piece(value: int) -> void:
		var raw := value & 15
		var base := raw - 8 if raw >= 9 else raw
		var side := (value >> 4) & 1
		v = (base + 8 if turned else base) | (side << 4)
		queue_redraw()

	func _draw() -> void:
		if host == null or v == 0:
			return
		PieceArt.paint(self, host.pal, v, size / 2.0, minf(size.x, size.y) * 0.8, host.face, host.stitches, {"font": host.f_face()})


## The stitched inner line of a button.
class Stitch extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for k in 4:
			draw_dashed_line(pts[k], pts[k + 1], color, 1.5, 5.0, true, true)
