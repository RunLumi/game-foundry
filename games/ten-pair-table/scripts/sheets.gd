extends RefCounted
## Ten Pair Table sheets: the "?" help sheet (rules in three illustrated steps, a key to every
## mark, and "Why?" for the last hint), the menu, the language list and the board-cleared sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Tile = preload("res://scripts/tile.gd")
const Pips = preload("res://scripts/pips.gd")
const I18n = preload("res://scripts/i18n.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Seal = preload("res://scripts/seal.gd")
const PairWall = preload("res://scripts/pair_wall.gd")

const PAPER := Color("#F6EEDF")
const INK := Color("#2B2623")
const SOFT_INK := Color("#5E5249")
const ACCENT_INK := Color("#7A4F08")
const SAFFRON := Color("#F0B13A")
const SAFFRON_EDGE := Color("#8A5E10")
const LINE := Color("#DCCFBA")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/ten-pair-table/"
const MINI := Vector2(44, 52)
const SMALL := Vector2(38, 46)

var host = null
var help_root: Control = null
var help_return: Control = null
var page := ""  # "help", "menu", "language", "win", or "" when no sheet is open
var lang_btn: Button = null
var open_url: Callable = OS.shell_open  # tests replace it


## A small diagram: a field of dots with a row, a column and a diagonal pair marked.
class _LineArt extends Control:
	const GAP := 30.0

	func _init() -> void:
		custom_minimum_size = Vector2(GAP * 6 + 14, GAP * 3 + 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		layout_direction = Control.LAYOUT_DIRECTION_LTR
		accessibility_name = I18n.t("A row, a column and a diagonal, each joining two tiles")

	func _p(c: int, r: int) -> Vector2:
		return Vector2(8 + c * GAP, 8 + r * GAP)

	func _draw() -> void:
		for r in 4:
			for c in 7:
				draw_circle(_p(c, r), 2.6, Color("#B9A98F"))
		var ink := Color("#2B2623")
		var hot := Color("#F0B13A")
		for pair in [[Vector2i(0, 0), Vector2i(2, 0)], [Vector2i(4, 0), Vector2i(4, 3)], [Vector2i(5, 1), Vector2i(6, 2)]]:
			var a := _p(pair[0].x, pair[0].y)
			var b := _p(pair[1].x, pair[1].y)
			draw_line(a, b, hot, 5.0, true)
			for e in [a, b]:
				draw_circle(e, 7.5, hot)
				draw_arc(e, 7.5, 0, TAU, 20, ink, 2.0, true)


## Two rows of dots: a line leaves the last tile of the first row at the edge and comes back in
## at the start of the second.
class _WrapArt extends Control:
	const GAP := 30.0

	func _init() -> void:
		custom_minimum_size = Vector2(GAP * 6 + 28, GAP + 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		layout_direction = Control.LAYOUT_DIRECTION_LTR
		accessibility_name = I18n.t("A line from the end of one row to the start of the next")

	func _draw() -> void:
		var hot := Color("#F0B13A")
		var ink := Color("#2B2623")
		for r in 2:
			for c in 7:
				draw_circle(Vector2(14 + c * GAP, 9 + r * GAP), 2.6, Color("#B9A98F"))
		var a := Vector2(14 + 5 * GAP, 9)
		var b := Vector2(14 + GAP, 9 + GAP)
		draw_line(a, Vector2(GAP * 6 + 28, 9), hot, 5.0, true)
		draw_line(Vector2(0, 9 + GAP), b, hot, 5.0, true)
		for e in [a, b]:
			draw_circle(e, 7.5, hot)
			draw_arc(e, 7.5, 0, TAU, 20, ink, 2.0, true)


## Seven days ending today: a filled tile with a tick for each daily board cleared, an outline
## for the rest, today underlined. No streak count.
class WeekRow extends Control:
	var marks: Array = []

	func _draw() -> void:
		var n := marks.size()
		var side := 24.0
		var gap := 12.0
		var x0 := (size.x - n * side - (n - 1) * gap) * 0.5
		for i in n:
			var r := Rect2(x0 + i * (side + gap), 1, side, side)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.bg_color = Color("#8DB39A") if marks[i] else Color(0, 0, 0, 0)
			sb.border_color = INK if marks[i] else SOFT_INK
			sb.set_border_width_all(2)
			draw_style_box(sb, r)
			if marks[i]:
				var c := r.get_center()
				draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4.5)]), INK, 2.5, true)
			if i == n - 1:
				draw_line(Vector2(r.position.x, r.end.y + 5), Vector2(r.end.x, r.end.y + 5), SAFFRON_EDGE, 3.0)


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null
	if page == "language":
		host.font_fallbacks()  # the list borrowed fonts for every script; the header goes back to its own
	page = ""


func is_open() -> bool:
	return host.sheet_layer.get_child_count() > 0


## Android's Back: the language list returns to the menu, every other sheet closes.
func back() -> void:
	if page == "language":
		open_menu(true)
	else:
		_close_and_return()


func _sheet(scrollable: bool = true, frac: float = 0.72, cap: float = 660.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.03, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PAPER, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * frac, cap))
		panel.add_child(sc)
		sc.add_child(v)
	else:
		panel.add_child(v)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long or larger text takes a second line
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := SAFFRON if primary else Color("#EBDFCB")
	Look.dress(b, {"normal": Look.key(fill, 12, SAFFRON_EDGE if primary else Color("#A38F73"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(SAFFRON, 12, SAFFRON_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _close_and_return() -> void:
	var back := help_return
	help_return = null
	close_sheets()
	host.render()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _mini(value: int, lifted: bool = false, hinted: bool = false, small: bool = false) -> Tile:
	var t := Tile.new()
	t.setup(value, host.look)
	t.custom_minimum_size = SMALL if small else MINI
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	t.lifted = lifted
	t.hinted = hinted
	t.focus_mode = Control.FOCUS_NONE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _sign(text: String, a11y: String) -> Label:
	var l := Look.label(null, text, host.f_title, 28, ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2(24, 0)
	l.text_direction = Control.TEXT_DIRECTION_LTR  # "= 10", also in Arabic and Hebrew
	l.accessibility_name = a11y
	return l


func _pips(left: int, spare: bool) -> Pips:
	var p := Pips.new()
	p.setup(R.ADDS_MAX, SAFFRON, SOFT_INK, INK)
	p.set_state(left, spare)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	help_root = v
	page = "help"
	v.name = "HelpSheet"
	_heading(v, I18n.t("How to play"), 28)
	_step(v, 1, I18n.t("Tap a tile, then a second one. They clear when they are equal, or add up to 10."), _illus_match())
	_step(v, 2, I18n.t("The two tiles must see each other along a row, a column or a diagonal. Cleared gaps do not block."), _LineArt.new())
	_step(v, 3, I18n.t("The end of a row runs on to the start of the next one."), _WrapArt.new())
	_step(v, 4, I18n.t("Stuck? Add rows copies every tile left onto the end. Clear the whole board to finish."), _illus_add())
	_heading(v, I18n.t("Key"))
	_key(v, _mini(6), I18n.t("Tile: a digit and that many dots"))
	_key(v, _mini(4, true), I18n.t("Picked tile: raised, with a notch. Tap a match"))
	_key(v, _mini(8, false, true), I18n.t("Dashed ring: the pair the hint shows"))
	_key(v, _way_icon(), I18n.t("Thick ring: this tile is in the way"))
	_key(v, _slot(), I18n.t("Empty slot: a cleared tile. Lines pass through it"))
	_key(v, _pips(4, true), I18n.t("Circles: how often you can still add rows. A ring is one used"))
	_key(v, _spare_icon(), I18n.t("Diamond: one free add when no pair is left"))
	_key(v, _back_icon(), I18n.t("Go back: returns to a place where the board can still be cleared"))
	_heading(v, I18n.t("Why?"))
	var reason: String = host.why_text()
	var why := _text(v, reason if reason != "" else I18n.t(NO_HINT))
	why.name = "WhyLabel"
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	_focus_later(close)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_title, 30, ACCENT_INK)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var l := _text(col, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if art != null:
		art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(art)


func _illus_match() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.layout_direction = Control.LAYOUT_DIRECTION_LTR  # sums read left to right in every language
	var one := _row(4)
	one.add_child(_mini(5, false, false, true))
	one.add_child(_sign("=", I18n.t("equals")))
	one.add_child(_mini(5, false, false, true))
	col.add_child(one)
	var two := _row(4)
	two.add_child(_mini(3, false, false, true))
	two.add_child(_sign("+", I18n.t("plus")))
	two.add_child(_mini(7, false, false, true))
	two.add_child(_sign("= 10", I18n.t("makes 10")))
	col.add_child(two)
	return col


func _illus_add() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var row := _row(4)
	for v in [3, 8]:
		row.add_child(_mini(v, false, false, true))
	row.add_child(_arrow())
	for v in [3, 8, 3, 8]:
		row.add_child(_mini(v, false, false, true))
	col.add_child(row)
	col.add_child(_pips(3, true))
	return col


## An arrow, drawn: no bundled font has the character, and iOS would show nothing.
func _arrow() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(30, 46)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.accessibility_name = I18n.t("becomes")
	c.draw.connect(func() -> void:
		var y := c.size.y / 2.0
		c.draw_line(Vector2(3, y), Vector2(26, y), ACCENT_INK, 3.0, true)
		c.draw_polyline(PackedVector2Array([Vector2(18, y - 7), Vector2(26, y), Vector2(18, y + 7)]), ACCENT_INK, 3.0, true))
	return c


func _way_icon() -> Tile:
	var t := _mini(4)
	t.in_way = true
	return t


## The saffron key button in small, with an arrow pointing back.
func _back_icon() -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(56, 34)
	p.layout_direction = Control.LAYOUT_DIRECTION_LTR
	p.add_theme_stylebox_override("panel", Look.key(SAFFRON, 10, SAFFRON_EDGE, 3))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.draw.connect(func() -> void:
		var c := Vector2(p.size.x, p.size.y - 3.0) * 0.5
		p.draw_line(c + Vector2(-9, 0), c + Vector2(12, 0), INK, 3.0, true)
		p.draw_polyline(PackedVector2Array([c + Vector2(-3, -7), c + Vector2(-11, 0), c + Vector2(-3, 7)]), INK, 3.0, true))
	return p


func _slot() -> Control:
	var c := Control.new()
	c.custom_minimum_size = MINI
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#2B2623")
		sb.border_color = Color("#8C7D6E")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(9)
		c.draw_style_box(sb, Rect2(Vector2.ZERO, MINI).grow(-2)))
	return c


func _spare_icon() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 28)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var d := Vector2(14, 14)
		var pts := PackedVector2Array([d + Vector2(0, -11), d + Vector2(10, 0), d + Vector2(0, 11), d + Vector2(-10, 0)])
		c.draw_colored_polygon(pts, SAFFRON)
		pts.append(pts[0])
		c.draw_polyline(pts, INK, 1.8, true))
	return c


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(112, 56)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet()
	page = "menu"
	_heading(v, I18n.t("Ten Pair"), 28)
	_daily_block(v)
	# During a daily board this brings the numbered board back, so the button says so.
	_button(v, I18n.t("Next board") if host.daily_day < 0 else I18n.t("Back to your board"), func() -> void:
		close_sheets()
		host.next_board()).name = "NextButton"
	_button(v, I18n.t("Start this board again"), func() -> void:
		close_sheets()
		host.restart_board()).name = "RestartButton"
	if host.boards_cleared > 0:
		_text(v, I18n.t("Boards cleared: %d") % host.boards_cleared).add_theme_font_override("font", host.f_ui_bold)
		var seals := HFlowContainer.new()  # wraps, so every seal fits a 375-wide sheet
		seals.name = "SealRow"
		seals.add_theme_constant_override("h_separation", 8)
		seals.add_theme_constant_override("v_separation", 6)
		v.add_child(seals)
		for m in Milestones.earned(host.boards_cleared):
			var s := Seal.new()
			s.setup(m, 44.0, host.f_digit, false, Milestones.line(m))
			seals.add_child(s)
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	lang_btn = _button(v, I18n.t("Language: %s") % _language_name(host.lang), open_language)
	lang_btn.name = "LanguageRow"
	if focus_language:
		_focus_later(lang_btn)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, SOFT_INK)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), _close_and_return, true)


## Today's board and the last seven days.
func _daily_block(v: VBoxContainer) -> void:
	var cleared: bool = host.daily_cleared_today()
	var b := _button(v, I18n.t("Board of the day: cleared") if cleared else I18n.t("Board of the day"), func() -> void:
		close_sheets()
		host.play_daily(), not cleared and host.daily_day != host.today())
	b.name = "DailyButton"
	_week_row(v)


func _week_row(v: VBoxContainer) -> void:
	var row := WeekRow.new()
	row.name = "WeekRow"
	row.marks = Daily.week(host.daily_cleared, host.today())
	row.custom_minimum_size = Vector2(0, 34)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = I18n.t("This week: %d of 7 daily boards cleared") % row.marks.count(true)
	v.add_child(row)


func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


## The language list: the device's language first, then each shipped language in its own name.
## Choosing one saves it, redraws the whole screen and returns to the menu.
func open_language() -> void:
	help_return = host.menu_btn
	host.font_fallbacks(true)
	var v := _sheet()
	page = "language"
	_heading(v, I18n.t("Language"), 28)
	for code in [""] + I18n.offered().map(func(p: Array) -> String: return p[0]):
		var choice: String = code
		var chosen: bool = host.lang == choice
		var b := _button(v, _language_name(choice), func() -> void:
			host.set_language(choice)
			host.relocalize()
			host.sheets.open_menu(true), chosen)
		if chosen:
			b.accessibility_name = I18n.t("%s, chosen") % _language_name(choice)
	_button(v, I18n.t("Back"), func() -> void: open_menu(true))


## The kit adds its sound, vibration, larger text and contrast switches from English keys: let
## Godot translate their text, and translate what a screen reader says. The statistics switch
## joins them a moment later, and only in store builds, so it is met as it enters the menu.
func _localize_kit(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for n in v.find_children(pattern, "BaseButton", true, false):
			_translate_switch(n)
			var home: Node = n.get_parent()
			if not home.child_entered_tree.is_connected(_on_switch_added):
				home.child_entered_tree.connect(_on_switch_added)


func _on_switch_added(n: Node) -> void:
	if n is BaseButton and n.name == &"TelemetryShareToggle":
		_translate_switch(n)


func _translate_switch(n: Node) -> void:
	var b := n as Button
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	# Every state: a switched-on label would fall back to the theme's white and vanish.
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, ACCENT_INK, Color("#9C8E80"), PAPER)
	b.toggled.connect(cb)
	return b


# ── board cleared ───────────────────────────────────────────────────────────
func show_win() -> void:
	if not R.won(host.st):
		return
	var v := _sheet(false)
	page = "win"
	var daily: bool = host.daily_day >= 0
	var tall: bool = host.get_viewport_rect().size.y >= 760.0
	var title := Look.label(v, I18n.t("Board of the day cleared") if daily else I18n.t("Board %d cleared") % host.board_no,
		host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	var pairs := PairWall.from_moves(R, host.board_no, host.st["moves"])
	var wall := PairWall.new()
	wall.name = "PairWall"
	wall.setup(pairs, 190.0 if tall else 128.0, not host.instant and not host.motion.reduced_motion,
		I18n.t("The wall you built: %d pairs, one brick each") % pairs.size())
	v.add_child(wall)
	Look.label(v, I18n.t("Pairs: %d") % pairs.size(), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var left := _pips(R.adds_left(host.st), not host.st["spare"])  # the adds you did not need
	left.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(left)
	if host.last_seal > 0:
		var seal := Seal.new()
		seal.setup(host.last_seal, 64.0 if tall else 52.0, host.f_digit, not host.instant and not host.motion.reduced_motion, Milestones.line(host.last_seal))
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(seal)
		Look.label(v, Milestones.line(host.last_seal), host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER).name = "SealLine"
	if daily:
		_week_row(v)
	_focus_later(_button(v, I18n.t("Back to your board") if daily else I18n.t("Next board"), func() -> void:
		close_sheets()
		host.next_board(), true))
	if not daily and not host.daily_cleared_today():
		_button(v, I18n.t("Board of the day"), func() -> void:
			close_sheets()
			host.play_daily()).name = "DailyButton"
	_button(v, I18n.t("Play this board again"), func() -> void:
		close_sheets()
		host.restart_board())
	if not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [SAFFRON, Color("#8DB39A"), Color("#F5EBDD")])
	Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
