extends RefCounted
## Four in a Row sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu, the language picker and the
## end-of-game sheet. Every text passed to a helper is already translated (I18n.t).

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Disc = preload("res://scripts/disc.gd")
const I18n = preload("res://scripts/i18n.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const MoreSheets = preload("res://scripts/more_sheets.gd")

const CREAM := Color("#F6EBD3")
const INK := Color("#10242A")
const SOFT_INK := Color("#3F5A60")
const TEAL := Color("#0E3B43")
const CORAL := Color("#F26B5B")
const CORAL_EDGE := Color("#A83A2C")
const LINE := Color("#DCCFB0")
const PAGE := Color("#072228")
const SHADOW := Color(0, 0, 0, 0.4)
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/four-in-a-row-table/"
const NO_HINT := "No hint used yet."

var host = null
var help_root: Control = null
var help_return: Control = null
var lang_btn: Button = null
var page := ""                       # the sheet that is open; "" when none is
var open_url: Callable = OS.shell_open
var more: MoreSheets = null           # the puzzle list, names and colors


func _init(h) -> void:
	host = h
	more = MoreSheets.new(self)


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root = null
	page = ""
	host.render.call_deferred()  # settings such as Larger text may have changed the page


func is_open() -> bool:
	return page != ""


## Android's Back button: a page opened from the menu returns to it, any other sheet closes.
func back() -> void:
	if page in ["language", "puzzles", "players"]:
		open_menu()
	else:
		_close_and_return()


## `id` names the page. A sheet with a text field sits at the top, clear of the keyboard.
func _sheet(id: String, scrollable: bool = true, frac: float = 0.72, cap: float = 660.0, dim_alpha: float = 0.66, at_top: bool = false) -> VBoxContainer:
	close_sheets()
	page = id
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.07, 0.09, dim_alpha)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CREAM, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	var inset := SafeArea.insets(host.get_viewport())
	if at_top:
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		panel.offset_top = 10.0 + inset["top"]
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_bottom = -10
	panel.offset_left = 10
	panel.offset_right = -10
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


## A full-width key-style button. `text` is already translated.
func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := CORAL if primary else Color("#EFE4CC")
	var edge := CORAL_EDGE if primary else Color("#A99A78")
	Look.dress(b, {"normal": Look.key(fill, 12, edge, 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(CORAL, 12, CORAL_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	return Look.label(v, text, host.f_title, size, INK)


func _text(v: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Look.label(v, text, host.f_ui, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.help_btn
	var v := _sheet("help")
	help_root = v
	v.name = "HelpSheet"
	_heading(v, I18n.t("How to play"), 28)
	_step(v, 1, I18n.t("Tap a column. Your disc drops to the lowest free space."), _art(7, Vector2(64, 104)))
	_step(v, 2, I18n.t("Take turns with the other player. Solid and ringed discs alternate."), _art(8, Vector2(200, 52)))
	_step(v, 3, I18n.t("Be first to line up four of your discs: across, up and down, or slanting."), _art(5, Vector2(220, 52)))
	_heading(v, I18n.t("Key"))
	_key(v, _tile(Disc.new(1, true)), I18n.t("Solid disc: you, or Player 1"))
	_key(v, _tile(Disc.new(2, true)), I18n.t("Ringed disc: the computer, or Player 2"))
	_key(v, _tile(_sized(Disc.new(3, true), Vector2(44, 52))), I18n.t("Marker above a column: where your disc will drop"))
	_key(v, _tile(_sized(Disc.new(4, true), Vector2(44, 52))), I18n.t("Gold outline on a column: where the hint points"))
	_key(v, _tile(_sized(Disc.new(5, true), Vector2(60, 40))), I18n.t("Gold line: the four discs that won"))
	_key(v, _tile(_sized(Disc.new(9, true), Vector2(64, 36))), I18n.t("Faint discs: a puzzle try, and the answer that stops it"))
	_heading(v, I18n.t("Why?"))
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(v, I18n.t("Close"), _close_and_return, true)
	close.accessibility_name = I18n.t("Close")
	_focus_later(close)


func _sized(d: Control, s: Vector2) -> Control:
	d.custom_minimum_size = s
	return d


## A drawn illustration on a dark tile (the discs are made for a dark board).
func _art(kind: int, s: Vector2) -> Control:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", Look.box(PAGE, 12, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(10, 8, 10, 8)))
	tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(_sized(Disc.new(kind, true), s))
	return tile


func _score(n: int, a11y: String) -> Label:
	var l := Look.label(null, str(n), host.f_num, 36, TEAL, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.accessibility_name = a11y
	return l


func _score_sep() -> Label:
	var l := Look.label(null, I18n.t("–"), host.f_num, 30, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.accessibility_name = I18n.t("to")
	return l


func _tile(icon: Control, min_size: Vector2 = Vector2(76, 62)) -> Control:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", Look.box(PAGE, 12, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(6, 6, 6, 6)))
	tile.custom_minimum_size = min_size
	tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon.custom_minimum_size == Vector2.ZERO:
		icon.custom_minimum_size = Vector2(44, 44)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(icon)
	return tile


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, TEAL)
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


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	row.add_child(icon)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet("menu")
	_heading(v, I18n.t("Four in a Row Table"), 28)
	_heading(v, I18n.t("Play against"), 20)
	var grid := GridContainer.new()
	grid.columns = _columns([I18n.t("Two players"), I18n.t("Puzzles")] + AI.LEVEL_NAMES.map(I18n.t))
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for i in AI.LEVEL_ORDER:
		_choice(grid, I18n.t(AI.LEVEL_NAMES[i]), "cpu" == host.mode and host.level == i, func() -> void:
			host.set_opponent("cpu", i)
			open_menu())
	_choice(grid, I18n.t("Two players"), host.mode == "two", func() -> void:
		host.set_opponent("two", host.level)
		open_menu())
	_choice(grid, I18n.t("Puzzles"), host.mode == "puzzle", more.open_puzzles)
	_button(v, I18n.t("Names and colors"), more.open_players).name = "PlayersButton"
	if host.games_played > 0:
		Look.label(v, I18n.t("Games won against the computer: %d of %d") % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	var wins_text := _wins_text()
	Look.label(v, wins_text, host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_LEFT, true).accessibility_name = wins_text
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	lang_btn = _button(v, I18n.t("Language: %s") % I18n.name_of(host.lang), func() -> void:
		open_language())
	_button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game())
	_text(v, I18n.t("Four of your discs in a row wins. A full board with no four is a draw."), 16, SOFT_INK)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, SOFT_INK)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), _close_and_return, true)
	if focus_language:
		_focus_later(lang_btn)


## Two buttons side by side, or one per row where the longest would not fit half the sheet.
func _columns(texts: Array) -> int:
	var px := roundi(18.0 * (Display.LARGE_SCALE if Display.large_text else 1.0))
	var room: float = (host.get_viewport_rect().size.x - 20.0 - 40.0 - 12.0 - 8.0) / 2.0 - 26.0
	for t in texts:
		if (host.f_ui_bold as Font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			return 1
	return 2


## Wins per level. Easy, Medium and Hard always; the other levels once they have one.
func _wins_text() -> String:
	var parts := PackedStringArray()
	for i in AI.LEVEL_ORDER:
		if i <= 2 or int(host.level_wins[i]) > 0:
			parts.append("%s %d" % [I18n.t(AI.LEVEL_NAMES[i]), host.level_wins[i]])
	return I18n.t("Wins: %s") % " · ".join(parts)


## The switches the kit adds (sound, vibration, larger text, high contrast) are built from
## English keys: let Godot translate their text, and translate what a screen reader says.
func _localize_kit(v: Node) -> void:
	var kit: Array = v.find_children("Feedback*Toggle", "BaseButton", true, false)
	kit.append_array(v.find_children("Display*Toggle", "BaseButton", true, false))
	for n in kit:
		_translate_switch(n)
		var home: Node = n.get_parent()
		if not home.child_entered_tree.is_connected(_on_switch_added):
			home.child_entered_tree.connect(_on_switch_added)


## The statistics switch joins the others a moment later, by itself.
func _on_switch_added(n: Node) -> void:
	if n is BaseButton and n.name == &"TelemetryShareToggle":
		_translate_switch(n)


func _translate_switch(n: Node) -> void:
	var b := n as BaseButton
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	(b as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


## The language picker: "Phone setting" first, then each language with a loaded translation in
## its own name. Choosing one saves it, redraws the whole screen and returns to the menu.
func open_language() -> void:
	help_return = host.menu_btn
	host._font_fallbacks(true)  # the list shows every language in its own script
	var v := _sheet("language")
	_heading(v, I18n.t("Language"), 28)
	for code in [""] + I18n.available():
		var choice: String = code
		_choice(v, I18n.name_of(choice), host.lang == choice, func() -> void:
			host.set_language(choice)
			host.relocalize()
			host.sheets.open_menu(true))
	_button(v, I18n.t("Back"), func() -> void:
		host.sheets.open_menu(true))


## One of the opponent choices: the chosen one is filled and bold, the others outlined.
## `text` is already translated.
func _choice(parent: Node, text: String, chosen: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = "%s%s" % [text, I18n.t(", chosen") if chosen else ""]
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := TEAL if chosen else Color("#EFE4CC")
	var ink := CREAM if chosen else INK
	var edge := Color("#06191D") if chosen else Color("#A99A78")
	var pad := Vector4(10, 8, 10, 8)
	var normal := Look.box(fill, 12, edge, 3 if chosen else 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": normal, "hover": Look.box(fill.lightened(0.08), 12, INK, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(CORAL, 12, CORAL_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(INK, 12), "ink": ink}, host.f_ui_bold if chosen else host.f_ui, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, TEAL, Color("#8FA3A6"), CREAM)
	b.toggled.connect(cb)
	return b


# ── end of game ─────────────────────────────────────────────────────────────
func _title_for(st: Dictionary) -> String:
	var w: int = st["winner"]
	if w == 0:
		return I18n.t("A draw")
	if host.mode == "two":
		return I18n.t("%s wins") % host.names[w - 1] if host.names[w - 1] != "" else I18n.t("Player %d wins") % w
	return I18n.t("You win") if w == 1 else I18n.t("Computer wins")


func show_game_end() -> void:
	if not host.st["over"]:
		return
	var st: Dictionary = host.st
	var v := _sheet("end", false, 0.72, 660.0, 0.28)
	v.add_theme_constant_override("separation", 10)
	var title := Look.label(v, _title_for(st), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.accessibility_name = title.text
	if host.first_win_due():
		var first := I18n.t("First win against %s.") % I18n.t(AI.LEVEL_NAMES[host.level])
		Look.label(v, first, host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER, true).accessibility_name = first
		host.mark_first_shown()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_tile(Disc.new(1, true), Vector2(60, 48)))
	row.add_child(_score(host.scores[0], I18n.t("%s wins: %d") % [host.seat_name(1), host.scores[0]]))
	row.add_child(_score_sep())
	row.add_child(_score(host.scores[1], I18n.t("%s wins: %d") % [host.seat_name(2), host.scores[1]]))
	row.add_child(_tile(Disc.new(2, true), Vector2(60, 48)))
	var buttons := HFlowContainer.new()  # side by side, or one above the other in a long language
	buttons.add_theme_constant_override("h_separation", 8)
	buttons.add_theme_constant_override("v_separation", 8)
	v.add_child(buttons)
	var nx := _button(buttons, I18n.t("Play again"), func() -> void:
		close_sheets()
		host.new_game(), true)
	_focus_later(nx)
	_button(buttons, I18n.t("View the board"), close_sheets)
	var offer: int = host.offered_level()
	if offer >= 0:
		var words := I18n.t("Harder: %s" if host.streak > 0 else "Easier: %s") % I18n.t(AI.LEVEL_NAMES[offer])
		_button(v, words, func() -> void:
			host.set_opponent("cpu", offer)
			close_sheets()
			host.new_game()).name = "OfferButton"
	if st["winner"] != 0 and (host.mode == "two" or st["winner"] == 1) and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [Disc.face_of(1), Color("#F2C14E"), Disc.face_of(2)])
	Feedback.play("solve" if st["winner"] == 1 or (host.mode == "two" and st["winner"] != 0) else "chime", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
