extends RefCounted
## The sheets: "?" help (three illustrated steps, a key to every mark, "Why?" for the last hint),
## the menu, the list of puzzles, the languages and the printed puzzle.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Cell = preload("res://scripts/cell.gd")
const Icon = preload("res://scripts/icon.gd")
const I18n = preload("res://scripts/i18n.gd")

const PAPER := Color("#2A323B")
const EDGE := Color("#3B4651")
const SLATE := Color("#1E242B")
const SLIP := Color("#F3EBDD")
const INK := Color("#1E242B")
const COPPER := Color("#D08A4E")
const COPPER_SOFT := Color("#F0C9A2")
const TEXT := Color("#EDE4D3")
const DIM := Color("#BCC4CC")
const SHADOW := Color(0, 0, 0, 0.35)
const NO_HINT := "No hint used yet."
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/codeword-press/"

var host = null
var page := ""  # the open sheet: help, menu, shelf, language or win; "" when none is
var come_back: Control = null  # the button that takes the focus back
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h


func is_open() -> bool:
	return page != ""


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page = ""


## One step back: the lists return to the menu, any other sheet closes.
func back() -> void:
	if page in ["language", "shelf"]:
		open_menu()
	else:
		close_and_return()


func close_and_return() -> void:
	close_sheets()
	if come_back != null and is_instance_valid(come_back) and come_back.is_inside_tree():
		come_back.grab_focus()
	come_back = null


func _sheet(name: String, scrollable: bool = true) -> VBoxContainer:
	close_sheets()
	page = name
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PAPER, 18, EDGE, 1, SHADOW, 24, Vector2(0, 8), Vector4(18, 18, 18, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var side := maxf(8.0, (host.get_viewport_rect().size.x - 560.0) / 2.0)
	panel.offset_left = side
	panel.offset_right = -side
	panel.offset_bottom = -8
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, minf(host.get_viewport_rect().size.y * 0.78, 700.0))
		panel.add_child(sc)
		var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar
		inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inset.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 12)
		sc.add_child(inset)
		inset.add_child(v)
	else:
		panel.add_child(v)
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _text(v: Control, text: String, font: Font, size: int, ink: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Look.label(v, text, font, size, ink, align)


func _dress(b: Button, primary: bool, size: int = 18) -> void:
	var fill := COPPER if primary else SLATE
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER.darkened(0.35) if primary else EDGE.lightened(0.2), 3),
		"hover": Look.key(fill.lightened(0.08), 12, COPPER_SOFT, 3), "pressed": Look.box(COPPER_SOFT if primary else EDGE, 12, COPPER_SOFT, 2),
		"focus": Look.focus_ring(COPPER_SOFT, 12), "ink": INK if primary else TEXT}, host.f_ui_bold, size)


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dress(b, primary)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


# ── help ("?") ──────────────────────────────────────────────────────────────
func open_help() -> void:
	come_back = host.help_btn
	var v := _sheet("help")
	v.name = "HelpSheet"
	_text(v, I18n.t("How to play"), host.f_title, 26)
	_step(v, 1, I18n.t("Every number is one letter, the same everywhere."), [_mini(7, "E"), _mini(12, "G"), _mini(12, "G")])
	if host.game_id == Games.CRYPTOGRAM:
		_step(v, 2, I18n.t("The words make an English saying. Start with the short words."), [_mini(3, "I"), _mini(19, "", false, true)])
	else:
		_step(v, 2, I18n.t("The English words cross. Tap a square, then its letter."), [_mini(3, "I"), _mini(19, "", false, true)])
	_step(v, 3, I18n.t("Some letters are given. Work out the rest."), [_mini(5, "T", true), _mini(9), _mini(7)])
	_text(v, I18n.t("Key"), host.f_title, 22)
	_key(v, _mini(19, "N", false, true), I18n.t("Copper with a bar: the number you chose"))
	_key(v, _mini(5, "T", true), I18n.t("Frame: a given letter. It stays"))
	_key(v, _mini(9, "A", false, false, true), I18n.t("Outline: the word the lamp points at"))
	_key(v, _mini_key("E", 7), I18n.t("Number on a key: where that letter stands"))
	_key(v, _round("hint"), I18n.t("Lamp: shows where to look, then the letter"))
	_key(v, _round("tick"), I18n.t("Tick: counts the letters that are not right"))
	_key(v, _round("undo"), I18n.t("Arrow: takes back the last step"))
	_key(v, _round("clear"), I18n.t("Cross: clears the number you chose"))
	_text(v, I18n.t("Why?"), host.f_title, 22)
	var why := _text(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18)
	why.name = "WhyLabel"
	_focus_later(_button(v, I18n.t("Close"), close_and_return, true))


func _step(v: VBoxContainer, n: int, text: String, art: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := _text(row, str(n), host.f_title, 28, COPPER_SOFT)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	_text(col, text, host.f_ui, 18)
	var squares := HBoxContainer.new()
	squares.layout_direction = Control.LAYOUT_DIRECTION_LTR
	squares.add_theme_constant_override("separation", 4)
	for c in art:
		squares.add_child(c)
	col.add_child(squares)


func _mini(code: int, letter: String = "", given: bool = false, on: bool = false, lit: bool = false) -> Control:
	var c := Cell.new()
	c.code = code
	c.f_letter = host.f_letter
	c.f_num = host.f_ui_bold
	c.in_text = host.game_id == Games.CRYPTOGRAM
	c.custom_minimum_size = Vector2(44, 50 if c.in_text else 44)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.focus_mode = Control.FOCUS_NONE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.paint(letter, given, on, lit)
	return c


func _mini_key(letter: String, n: int) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(50, 44)
	p.add_theme_stylebox_override("panel", Look.box(SLATE, 9, EDGE.lightened(0.2), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 2, 5, 2)))
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	p.add_child(row)
	Look.label(row, letter, host.f_ui_bold, 21, TEXT, HORIZONTAL_ALIGNMENT_LEFT, false)
	Look.label(row, str(n), host.f_ui_bold, 16, COPPER_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, false).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return p


func _round(kind: String) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(48, 44)
	p.add_theme_stylebox_override("panel", Look.box(SLATE, 22, EDGE.lightened(0.2), 2))
	p.add_child(Icon.new(kind, COPPER_SOFT if kind == "hint" else TEXT))
	return p


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(56, 52)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	holder.add_child(icon)
	row.add_child(holder)
	_text(row, text, host.f_ui, 18).size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus: String = "") -> void:
	come_back = host.menu_btn
	var v := _sheet("menu")
	_text(v, "Codeword Press", host.f_title, 26)
	_game_picker(v)
	var printed: bool = host.solved.has(host.today_index())
	var today := _button(v, I18n.t("Today's puzzle, printed") if printed else I18n.t("Today's puzzle"), func() -> void: host.go_to(host.today_index()), not printed)
	today.name = "TodayButton"
	_button(v, I18n.t("All puzzles, %d of %d printed") % [host.solved.size(), Games.count(host.game_id)], open_shelf).name = "ShelfButton"
	_button(v, I18n.t("Start over"), host.restart_press).name = "RestartButton"
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	for t in v.find_children("Display*Toggle", "BaseButton", true, false):
		(t as BaseButton).toggled.connect(func(_on: bool) -> void: host.repaint())
	var lang_btn := _button(v, I18n.t("Language: %s") % _language_name(), open_languages)
	lang_btn.name = "LanguageRow"
	if focus == "language":
		_focus_later(lang_btn)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, DIM)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), close_and_return, true)


## Codewords or Cryptograms. The chosen one carries a tick, not only a colour.
func _game_picker(v: VBoxContainer) -> void:
	for id in Games.IDS:
		var on: bool = host.game_id == id
		var text := I18n.t(Games.title(id))
		var b := _button(v, text, func() -> void: host.change_game(id), on)
		b.name = "Game_" + id
		if on:
			b.add_child(Icon.new("chosen", INK))
			b.accessibility_name = I18n.t("%s, chosen") % text
	_text(v, I18n.t("Each game keeps its place."), host.f_ui, 16, DIM)


## Every puzzle of the game, by number. A printed one is copper and ticked.
func open_shelf() -> void:
	come_back = host.menu_btn
	var v := _sheet("shelf")
	v.name = "ShelfSheet"
	_text(v, I18n.t(Games.title(host.game_id)), host.f_title, 26)
	var g := GridContainer.new()
	g.columns = 5
	g.layout_direction = Control.LAYOUT_DIRECTION_LTR
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for i in Games.count(host.game_id):
		var printed: bool = host.solved.has(i)
		var here: bool = i == host.index
		var b := Button.new()
		b.text = str(i + 1)
		b.custom_minimum_size = Vector2(44, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var none := Color(0, 0, 0, 0)
		var pad := Vector4(4, 2, 4, 20)
		var fill := COPPER if printed else SLATE
		Look.dress(b, {"normal": Look.box(fill, 10, COPPER_SOFT if here else EDGE.lightened(0.2), 3 if here else 1, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(fill.lightened(0.1), 10, COPPER_SOFT, 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(EDGE, 10, COPPER_SOFT, 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(COPPER_SOFT, 10), "ink": INK if printed else TEXT}, host.f_ui_bold, 18)
		b.accessibility_name = "%d, %s" % [i + 1, I18n.t("printed") if printed else I18n.t("not printed yet")]
		if printed:
			var tick := Icon.new("tick", INK)
			tick.anchor_top = 0.5
			b.add_child(tick)
		b.pressed.connect(host.go_to.bind(i))
		g.add_child(b)
		if here:
			_focus_later(b)
	_button(v, I18n.t("Back"), open_menu)


## The kit adds its own switches with English labels; these are its texts in our table. The
## statistics switch joins them a moment later, and only in store builds, so it is met as it
## enters the menu.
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
	var b := n as BaseButton
	b.set("text", I18n.t(str(b.get("text"))))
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
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, TEXT)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, COPPER, EDGE.lightened(0.2), SLIP)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_name() -> String:
	return I18n.t("Device language") if host.lang == "" else I18n.name_of(host.lang)


## Every shipped language, each written in its own script. Picking one redraws the game in it.
func open_languages() -> void:
	come_back = host.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title], true)
	var v := _sheet("language")
	v.name = "LanguageSheet"
	_text(v, I18n.t("Language"), host.f_title, 26)
	_text(v, I18n.t("The puzzles stay in English."), host.f_ui, 16, DIM)
	for pair in [["", I18n.t("Device language")]] + I18n.offered():
		var code: String = pair[0]
		var on: bool = host.lang == code
		var b := _button(v, pair[1], func() -> void:
			if host.lang != code:
				host.set_language(code)
			host.sheets.open_menu("language"), on)
		b.name = "Lang_" + code
		if on:
			b.accessibility_name = I18n.t("%s, chosen") % pair[1]
			b.add_child(Icon.new("chosen", INK))
			_focus_later(b)
	_button(v, I18n.t("Back"), func() -> void: open_menu("language"))


# ── printed ─────────────────────────────────────────────────────────────────
func show_win() -> void:
	if not host.done() or is_open():
		return
	come_back = host.menu_btn
	var v := _sheet("win", false)
	v.name = "WinSheet"
	var stamp := PanelContainer.new()
	var sb := Look.box(Color(0, 0, 0, 0), 8, COPPER, 4, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(16, 4, 16, 4))
	sb.draw_center = false
	stamp.add_theme_stylebox_override("panel", sb)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# A long word gets smaller type: Larger text must still fit the narrowest phone.
	var word := I18n.t("PRINTED")
	var room: float = (host.get_viewport_rect().size.x - 110.0) / Display.LARGE_SCALE
	var px := clampi(int(34.0 * room / maxf(1.0, host.f_title.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x)), 18, 34)
	Look.label(stamp, word, host.f_title, px, COPPER_SOFT, HORIZONTAL_ALIGNMENT_CENTER, false)
	v.add_child(stamp)
	if host.game_id == Games.CRYPTOGRAM:
		var saying := _text(v, _sentence(Games.saying(host.puzzle())), host.f_title, 24, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		saying.name = "Saying"
	_text(v, I18n.t("%d of %d printed") % [host.solved.size(), Games.count(host.game_id)], host.f_ui, 17, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_focus_later(_button(v, I18n.t("Next puzzle"), host.next, true))
	var other: String = Games.CODEWORD if host.game_id == Games.CRYPTOGRAM else Games.CRYPTOGRAM
	_button(v, I18n.t(Games.title(other)), func() -> void: host.change_game(other)).name = "OtherGame"
	_button(v, I18n.t("View the puzzle"), close_and_return)
	host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [COPPER, COPPER_SOFT, SLIP, TEXT])
	if host.motion.reduced_motion:
		return
	stamp.modulate.a = 0.0
	(func() -> void:
		if not is_instance_valid(stamp) or not stamp.is_inside_tree():
			return
		stamp.pivot_offset = stamp.size / 2.0
		stamp.scale = Vector2(1.8, 1.8)
		var tw := stamp.create_tween().set_parallel(true)
		tw.tween_property(stamp, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(stamp, "rotation_degrees", -4.0, 0.32)
		tw.tween_property(stamp, "modulate:a", 1.0, 0.12)).call_deferred()


static func _sentence(text: String) -> String:
	return text.substr(0, 1) + text.substr(1).to_lower() + "."
