extends RefCounted
## Dominoes Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the end-of-round sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const PageKit = preload("res://scripts/page_kit.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const Slot = preload("res://scripts/end_slot.gd")
const Board = preload("res://scripts/board.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#F6EDD6")
const INK := Color("#1B1F1D")
const SOFT_INK := Color("#46524B")
const GREEN := Color("#1F3A33")
const GOLD := Color("#C9892B")
const GOLD_EDGE := Color("#6B4410")
const LINE := Color("#D9CDB0")
const SHADOW := Color(0, 0, 0, 0.4)
const T = preload("res://scripts/train_rules.gd")
const Marks = preload("res://scripts/train_marks.gd")
const TrainBoard = preload("res://scripts/train_board.gd")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/dominoes-table/"
const NO_HINT := "No hint used yet."
const MINI_V := Vector2(30, 52)
const MINI_H := Vector2(56, 28)
const TINY_V := Vector2(28, 49)

var host = null
var help_root: Control = null
var help_return: Control = null
## Which sheet is open: "", "help", "menu", "language" or "end".
var page := ""
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null
	page = ""


func is_open() -> bool:
	return host.sheet_layer != null and host.sheet_layer.get_child_count() > 0


## Android Back: the language list returns to the menu, any other sheet closes.
func back() -> void:
	if page == "language":
		open_menu("language")
	else:
		_close_and_return()


func _sheet(scrollable: bool = true, frac: float = 0.72, cap: float = 660.0) -> VBoxContainer:
	close_sheets()
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.05, 0.64)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(IVORY, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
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
		sc.add_theme_constant_override("scrollbar_v_separation", 8)
		sc.add_theme_constant_override("scrollbar_h_separation", 8)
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
	b.text = I18n.t(text)
	b.accessibility_name = b.text
	b.custom_minimum_size = Vector2(0, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if primary else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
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
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, I18n.t(text), host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, I18n.t(text), host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ── display-only tiles for the sheets ───────────────────────────────────────
func _mini(first: int, second: int, vertical: bool = true, dims: Vector2 = Vector2.ZERO) -> Tile:
	var d := Tile.new()
	d.setup(host.look, first, second)
	d.vertical = vertical
	var sz := dims if dims != Vector2.ZERO else (MINI_V if vertical else MINI_H)
	d.custom_minimum_size = sz
	d.size = sz
	d.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	d.make_inert()
	return d


func _mini_back(vertical: bool = true) -> Tile:
	var d := _mini(0, 0, vertical)
	d.face_down = true
	return d


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	return row


func _arrow() -> Label:
	var l := Look.label(null, "→", host.f_title, 28, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(30, 0)
	l.accessibility_name = I18n.t("then")
	return l


func _yard_icon() -> Control:
	var y := Board._Boneyard.new(host)
	y.count = 3
	y.size = Vector2(66, 54)
	y.custom_minimum_size = y.size
	y.mouse_filter = Control.MOUSE_FILTER_IGNORE
	y.focus_mode = Control.FOCUS_NONE
	return y


func _slot_icon(lit: bool) -> Control:
	var s := Slot.new()
	s.setup(host.look)
	s.side = "r"
	s.value = 5
	s.vis = 30.0
	s.ghost_col = Color(SOFT_INK, 0.9)
	s.lit = lit
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(54, 48)
	s.size = Vector2(54, 48)
	return s


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet()
	page = "help"
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	if host.is_train():
		_train_help(v)
	else:
		_line_help(v)
	_heading(v, "Why?")
	var reason: String = host.train.why if host.is_train() else host.why_text
	var why := Look.label(v, reason if reason != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, "Close", _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	_focus_later(close)


## The rules and the key for Draw, Block and All Fives.
func _line_help(v: VBoxContainer) -> void:
	var fives: bool = host.st["mode"] == "fives"
	_step(v, 1, "Play a tile that matches a number at either end of the line.", _illus_match())
	if fives:
		_step(v, 2, "Add up the open ends. When the sum is a multiple of five, you score it. A double at an end counts both halves.", _illus_fives())
		_step(v, 3, "The first double is the spinner: once both its long sides are covered, you may also play on its two ends.", null)
		_step(v, 4, I18n.t("No match? Draw until a tile fits. Going out scores the pips in the other hand, rounded to five. First to %d wins.") % R.target("fives"), _illus_draw())
	else:
		_step(v, 2, "No match? Draw from the boneyard until a tile fits.", _illus_draw())
		_step(v, 3, I18n.t("Play your last tile to win the round. You score the pips left in the other hand. First to %d wins.") % R.TARGET, _illus_score())
	_heading(v, "Key")
	_key(v, _yard_icon(), "Boneyard: tap it to draw when nothing fits")
	_tile_keys(v, host.look)
	_key(v, _slot_icon(true), "Gold end with an arrow: tap to place the chosen tile")
	_key(v, _slot_icon(false), "Dashed end: the number the next tile must match")
	if fives:
		var sum := Board._Count.new(host)
		sum.show_count(15, Rect2(0, 0, 100, 28))
		sum.custom_minimum_size = Vector2(100, 28)
		_key(v, sum, "The sum of the open ends: gold when it scores")
		var scores := _mini(5, 5)
		scores.custom_minimum_size = Vector2(44, 76)
		scores.points = 10
		_key(v, scores, "Gold number on a tile: the points it scores now")
	var last := _mini(2, 5, false)
	last.last = true
	_key(v, last, "Gold bar under a tile: the last one played")
	_key(v, _mini_back(), "Face-down tiles: the computer's hand")
	_key(v, _pip_icon(), "Pips: the total on your tiles")


## The marks a tile in your hand can wear, the same in every game.
func _tile_keys(v: VBoxContainer, _lk: Dictionary) -> void:
	var lit := _mini(4, 2)
	lit.lit = true
	_key(v, lit, "Raised tile with a gold edge: you can play it")
	var chosen := _mini(6, 3)
	chosen.chosen = true
	_key(v, chosen, "Chosen tile: now tap a lit end")
	var hint := _mini(5, 5)
	hint.hinted = true
	_key(v, hint, "Gold marker above a tile: where the hint points")


func _train_help(v: VBoxContainer) -> void:
	_step(v, 1, "Every train starts from the hub. Lay one tile a turn: on your own train, on the Mexican Train, or on any train with a flag.", _illus_train())
	_step(v, 2, "Nothing fits? Draw one tile. If it does not fit either, pass: your train gets a flag until you play on it again.", _illus_draw())
	_step(v, 3, I18n.t("After a double, a tile must cover it at once. If you cannot, the next player must.") + " "
		+ I18n.t("When every tile with that number is on the table, no cover is needed."), null)
	_step(v, 4, "The round ends when someone is out of tiles or nobody can play. Pips left count against you: the lowest total after the last round wins.", _illus_score())
	_heading(v, "Key")
	_key(v, _drawn(Marks.flag), "Flag: the train is open, everyone may play there")
	_key(v, _drawn(Marks.barrier), "Barrier: closed, only its owner may play there")
	_key(v, _drawn(_engine_icon), "Engine: the Mexican Train, always open")
	_key(v, _train_end(true), "Gold number with an arrow: tap that train to play there")
	_key(v, _train_end(false), "Dashed number: what the next tile must match")
	_tile_keys(v, host.train.look())
	var arrange := TrainBoard._SortButton.new(host)
	arrange.on = true
	_mute(arrange, Vector2(76, 48))
	_key(v, arrange, "Lays your tiles out as your longest train")
	_key(v, _yard_icon(), "Boneyard: tap it to draw when nothing fits")
	_key(v, _pip_icon(), "Pips: the total on your tiles")


## A mark from the table on a dark chip, as it looks there.
func _drawn(paint: Callable) -> Control:
	var c := Control.new()
	_mute(c, Vector2(56, 44))
	c.draw.connect(func() -> void:
		c.draw_style_box(Look.box(GREEN, 10), Rect2(Vector2.ZERO, c.size))
		var at := c.size / 2.0
		if paint == Callable(Marks, "flag"):
			Marks.flag(c, at, GOLD, IVORY)
		elif paint == Callable(Marks, "barrier"):
			Marks.barrier(c, at, IVORY)
		else:
			paint.call(c, at))
	return c


func _engine_icon(c: Control, at: Vector2) -> void:
	Marks.engine(c, at - Vector2(8, 0), IVORY, GREEN)


func _train_end(lit: bool) -> Control:
	var c := Control.new()
	_mute(c, Vector2(64, 44))
	c.draw.connect(func() -> void:
		c.draw_style_box(Look.box(GREEN, 10), Rect2(Vector2.ZERO, c.size))
		Marks.paint_end(c, Rect2(12, 5, 34, 34), 6, lit, false, true, host))
	return c


func _mute(c: Control, size: Vector2) -> void:
	c.custom_minimum_size = size
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.focus_mode = Control.FOCUS_NONE


func _illus_train() -> Control:
	var row := _row(3)
	for pr in [[9, 9], [9, 4], [4, 7]]:
		var d := _mini(pr[0], pr[1], false)
		d.look = host.train.look()
		row.add_child(d)
	return row


func _illus_fives() -> Control:
	var row := _row(3)
	for pr in [[5, 5], [5, 3], [3, 0]]:
		row.add_child(_mini(pr[0], pr[1], false))
	var sum := Look.label(null, "5 + 5 + 0 = 10", host.f_num, 20, GREEN)
	sum.autowrap_mode = TextServer.AUTOWRAP_OFF
	sum.text_direction = Control.TEXT_DIRECTION_LTR
	sum.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.add_child(row)
	col.add_child(sum)
	return col


func _pip_icon() -> Control:
	var i := Board._PipIcon.new(host)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(44, 24)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(i)
	return holder


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, GREEN)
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
		col.add_child(art)


func _illus_match() -> Control:
	var row := _row(3)
	row.add_child(_mini(4, 2, false))
	row.add_child(_mini(2, 5, false))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 1)
	row.add_child(gap)
	row.add_child(_slot_icon(false))
	return row


func _illus_draw() -> Control:
	var row := _row(8)
	row.add_child(_yard_icon())
	row.add_child(_arrow())
	row.add_child(_mini(3, 5))
	return row


func _illus_score() -> Control:
	var row := _row(6)
	row.add_child(_mini(6, 1))
	row.add_child(_mini(3, 2))
	var eq := Look.label(null, "= 12", host.f_num, 28, GREEN)
	eq.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq.autowrap_mode = TextServer.AUTOWRAP_OFF
	eq.custom_minimum_size = Vector2(80, 0)
	eq.accessibility_name = I18n.t("equals 12 pips")
	row.add_child(eq)
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	text = I18n.t(text)
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(100 if icon.custom_minimum_size.x > 76.0 else 78, 80)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	help_return = host.menu_btn
	var v := _sheet()
	page = "menu"
	_heading(v, "Game", 24)
	var grid := GridContainer.new()
	grid.columns = 2 if PageKit.two_columns(host) else 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for m in host.GAMES:
		_mode_button(grid, m)
	var about: String = {"draw": "Nothing fits? Draw from the boneyard until a tile does.", "block": "No drawing: with nothing to play you pass.",
		"fives": "Score when the open ends add up to a multiple of five.", "train": "Build your own train, and play on every train with a flag."}[host.mode]
	_text(v, about, 17, SOFT_INK)
	_text(v, "Each game keeps its place when you change to another.", 16, SOFT_INK)
	if host.is_train():
		_choice_row(v, "Players", [2, 3, 4], host.train.players, "%d players", func(n: int) -> void:
			host.train.players = n)
		_choice_row(v, "Rounds", [5, 10], host.train.length, "%d rounds", func(n: int) -> void:
			host.train.length = n)
		_text(v, "A change of players or rounds starts a new game.", 16, SOFT_INK)
	if host.mode == "fives":
		v.add_child(_switch("ShowPointsToggle", "Show the points before you play", host.show_points, func(on: bool) -> void:
			host.show_points = on
			host.persist()
			host.render()))
	_button(v, "New game", func() -> void:
		close_sheets()
		host.new_game())
	_heading(v, "Computer", 22)
	var levels := _row(8)
	v.add_child(levels)
	_level_button(levels, "Relaxed", "relaxed")
	_level_button(levels, "Sharp", "sharp")
	_text(v, "Sharp plans ahead from the tiles it can see. No computer ever looks at your tiles, and everyone draws from the same shuffle.", 16, SOFT_INK)
	_heading(v, "Settings", 22)
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	# The kit's switches show translated text on their own (auto-translate); their spoken
	# names come from the string table here.
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	_heading(v, "Language", 22)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	if host.games_played > 0:
		_text(v, I18n.t("Games won %d of %d") % [host.games_won, host.games_played])
	if host.rounds_played > 0:
		_text(v, I18n.t("Rounds won %d of %d") % [host.rounds_won, host.rounds_played])
	_text(v, "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off).", 16, SOFT_INK)
	var privacy := _button(v, "Privacy policy", func() -> void:
		open_url.call(PRIVACY_URL))
	privacy.name = "PrivacyButton"
	var support := _button(v, "Help and contact", func() -> void:
		open_url.call(SUPPORT_URL))
	support.name = "SupportButton"
	_button(v, "Close", _close_and_return, true)
	if refocus == "language":
		_focus_later(lang_btn)
	elif refocus != "":
		var fb := v.find_child("Level" + refocus.capitalize(), true, false)
		if fb != null:
			_focus_later(fb)


## Buttons for one number setting of Mexican Train; a change deals a new game.
func _choice_row(v: Control, title: String, values: Array, now: int, spoken: String, apply: Callable) -> void:
	_heading(v, title, 20)
	var row := _row(8)
	v.add_child(row)
	for n in values:
		var on: bool = n == now
		var b := _button(row, str(n) + (" ✓" if on else ""), func() -> void:
			if n == now:
				_close_and_return()
				return
			apply.call(n)
			close_sheets()
			host.train.new_game(), on)
		b.name = "%s%d" % [title, n]
		b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % (I18n.t(spoken) % n)


func _level_button(parent: Node, text: String, level: String) -> Button:
	var on: bool = host.opp_level == level
	var b := Button.new()
	b.name = "Level" + level.capitalize()
	b.text = I18n.t(text) + (" ✓" if on else "")
	b.accessibility_name = (I18n.t("Computer: %s, selected") if on else I18n.t("Computer: %s")) % I18n.t(text)
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if on else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if host.opp_level != level:
			host.opp_level = level
			host.persist()
			open_menu(level))
	parent.add_child(b)
	return b


func _mode_button(parent: Node, m: String) -> Button:
	var on: bool = host.mode == m
	var b := _button(parent, "", func() -> void:
		if on:
			_close_and_return()
		else:
			host.set_mode(m), on)
	b.name = "Mode" + m.capitalize()
	b.text = host.mode_name(m) + ("\u00a0✓" if on else "")
	b.custom_minimum_size = Vector2(0, 60)
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % host.mode_name(m)
	return b


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = I18n.t(text)
	b.accessibility_name = b.text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.custom_minimum_size.y = 48
	# Long labels (Burmese "High contrast") wrap instead of pushing the sheet off screen;
	# the kit's switches are copies of this one and wrap too.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, GREEN, Color("#8A958F"), IVORY)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.lang)


## Every language, each written in its own script, plus "Device language". Picking one
## rebuilds the screen in that language and returns to the menu.
func open_languages() -> void:
	help_return = host.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet(true, 0.8, 760.0)
	page = "language"
	v.name = "LanguageSheet"
	_heading(v, "Language", 28)
	var device := _choice(v, I18n.t("Device language"), host.lang == "", "")
	device.name = "LangDevice"
	var chosen: Button = device
	for p in I18n.LANGS:
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		if host.lang == p[0]:
			chosen = b
	_button(v, "Close", func() -> void:
		open_menu("language"), true)
	_focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text + (" ✓" if on else "")
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := GOLD if on else Color("#E8DDC2")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else Color("#9C9275"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu("language")
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── end of round ────────────────────────────────────────────────────────────
## The status line once a round is over.
func result_line(res: Dictionary) -> String:
	var winner: int = res.get("winner", -1)
	var pts: int = res.get("points", 0)
	match str(res.get("kind", "")):
		"domino":
			return I18n.t("You went out. You score %d.") % pts if winner == 0 else I18n.t("Computer went out. It scores %d.") % pts
		"block":
			return I18n.t("Blocked. You win by %d.") % pts if winner == 0 else I18n.t("Blocked. Computer wins by %d.") % pts
		"tie":
			return I18n.t("Blocked. A tie, no score.")
	return I18n.t("Round over.")


func _title_for(res: Dictionary, match_win: int) -> String:
	if match_win == 0:
		return I18n.t("You win the game")
	if match_win == 1:
		return I18n.t("Computer wins the game")
	var winner: int = res.get("winner", -1)
	match str(res.get("kind", "")):
		"domino":
			return I18n.t("Domino. You went out") if winner == 0 else I18n.t("Computer went out")
		"block":
			return I18n.t("Blocked. You win") if winner == 0 else I18n.t("Blocked. Computer wins")
	return I18n.t("Blocked. A tie")


## One side's remaining tiles, face up, with their pip total.
func _tiles_row(v: VBoxContainer, who: String, hand: Array) -> void:
	var total := R.hand_pips(hand)
	var cap := I18n.t("%s · pips left: %d") % [who, total]
	if hand.is_empty():
		cap = I18n.t("%s · no tiles left") % who
	var l := Look.label(v, cap, host.f_ui_bold, 16, SOFT_INK)
	l.accessibility_name = cap
	if hand.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.accessibility_name = I18n.t("%s: tiles") % who
	var sorted: Array = hand.duplicate()
	sorted.sort()
	for t in sorted:
		var d := _mini(R.high(t), R.low(t), true, TINY_V)
		d.accessibility_name = R.spoken(t)
		flow.add_child(d)
	v.add_child(flow)


func show_round_end() -> void:
	if host.st["phase"] != "over":
		return
	var res: Dictionary = host.st["result"]
	if host.is_train():
		return
	var mw := R.match_winner(host.scores, host.st["mode"])
	var v := _sheet(false)
	page = "end"
	var title := Look.label(v, _title_for(res, mw), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	var winner: int = res.get("winner", -1)
	if winner >= 0:
		var big := Look.label(v, "+%d" % res["points"], host.f_num, 40, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
		big.text_direction = Control.TEXT_DIRECTION_LTR  # "+30", not "30+", in Arabic and Hebrew
		big.accessibility_name = (I18n.t("You score %d") if winner == 0 else I18n.t("Computer scores %d")) % res["points"]
	var score := Look.label(v, I18n.t("You %d · Computer %d") % [host.scores[0], host.scores[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	score.accessibility_name = score.text
	var hands: Array = host.st["hands"]
	if str(res.get("kind", "")) == "domino":
		var other := 1 - winner
		_tiles_row(v, I18n.t("Computer") if other == 1 else I18n.t("You"), hands[other])
	else:
		_tiles_row(v, I18n.t("You"), hands[0])
		_tiles_row(v, I18n.t("Computer"), hands[1])
	var nx := _button(v, "New game" if mw >= 0 else "Next round", _go_on, true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [GREEN, GOLD, IVORY])
	Feedback.play("solve" if winner == 0 else "chime", host)


## A scrolling sheet with little in it is only as tall as its content. Measured once the text
## has wrapped, two frames after the sheet was built.
func _shrink(v: VBoxContainer) -> void:
	var sc := v.get_parent() as ScrollContainer
	for i in 2:
		await host.get_tree().process_frame
	if not is_instance_valid(sc) or not sc.is_inside_tree():
		return
	var fit := v.get_combined_minimum_size().y + 6.0
	if fit < sc.custom_minimum_size.y:
		sc.custom_minimum_size.y = fit
		var panel := sc.get_parent_control()
		panel.offset_top = panel.offset_bottom  # as tall as the content, growing upward


func _go_on() -> void:
	close_sheets()
	host._on_key()


## Mexican Train: every hand face up, what it costs and the totals, best first.
func show_train_end() -> void:
	var g = host.train
	if not host.is_train() or g.st["phase"] != "over":
		return
	var res: Dictionary = g.st["result"]
	var ahead: Array = T.leaders(g.totals)
	var v := _sheet(true, 0.8, 760.0)
	page = "end"
	var headline := I18n.t("Round over.")
	if g.last_round():
		headline = I18n.t("You win the game") if ahead == [0] else (I18n.t("A shared win") if 0 in ahead else I18n.t("%s wins the game") % g.player_name(ahead[0]))
	elif res["kind"] == "block":
		headline = I18n.t("Nobody can play")
	elif res["winner"] == 0:
		headline = I18n.t("Domino. You went out")
	else:
		headline = I18n.t("%s went out") % g.player_name(res["winner"])
	var title := Look.label(v, headline, host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	_text(v, I18n.t("Round %d of %d. The lowest total wins.") % [g.round_no(), g.length], 17, SOFT_INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var order: Array = range(g.totals.size())
	order.sort_custom(func(a: int, b: int) -> bool: return g.totals[a] < g.totals[b] or (g.totals[a] == g.totals[b] and a < b))
	for i in order:
		_train_result(v, g, i, int(res["pips"][i]))
	var nx := _button(v, "New game" if g.last_round() else "Next round", _go_on, true)
	_focus_later(nx)
	_button(v, "View the table", close_sheets)
	var won: bool = 0 in ahead if g.last_round() else res["winner"] == 0
	_shrink(v)
	if won and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, g.board.root.get_global_rect().get_center(), [GREEN, GOLD, IVORY])
	Feedback.play("solve" if won else "chime", host)


func _train_result(v: VBoxContainer, g, i: int, left: int) -> void:
	var row := _row(8)
	v.add_child(row)
	var who := Look.label(row, g.player_name(i), host.f_ui_bold, 20, INK)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var got := Look.label(row, "+%d" % left, host.f_ui, 18, SOFT_INK)
	var total := Look.label(row, str(g.totals[i]), host.f_num, 28, GREEN)
	for l in [got, total]:
		l.size_flags_horizontal = Control.SIZE_SHRINK_END
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.text_direction = Control.TEXT_DIRECTION_LTR
	got.accessibility_name = I18n.t("%d pips left") % left
	total.accessibility_name = I18n.t("total %d") % g.totals[i]
	total.custom_minimum_size.x = 48
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hand: Array = (g.st["hands"][i] as Array).duplicate()
	if hand.is_empty():
		return
	hand.sort()
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 6)
	flow.accessibility_name = I18n.t("%s: tiles") % g.player_name(i)
	for t in hand:
		var d := _mini(T.high(t), T.low(t), true, TINY_V)
		d.look = g.look()
		d.accessibility_name = I18n.spoken_pair(T.high(t), T.low(t))
		flow.add_child(d)
	v.add_child(flow)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
