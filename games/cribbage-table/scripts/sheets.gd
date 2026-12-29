extends RefCounted
## Cribbage Table sheets, drawn over the table: "?" (the rules in three illustrated steps, what
## scores, a key to every mark, and "Why?" for the last hint), the menu, the language list, the
## last hand with your throw, and the end of a match. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/card.gd")
const Hud = preload("res://scripts/hud.gd")
const Marks = preload("res://scripts/marks.gd")
const LastHandSheet = preload("res://scripts/last_hand_sheet.gd")
const I18n = preload("res://scripts/i18n.gd")

const CREAM := Color("#FFFBF2")
const INK := Color("#2A1E17")
const SOFT_INK := Color("#5A4636")
const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const MAPLE := Color("#E5BE86")
const MAPLE_PALE := Color("#F3DFC0")
const MAPLE_DEEP := Color("#B98B52")
const GOLD := Color("#E8B04A")
const GOLD_EDGE := Color("#9C6A1C")
const SHADOW := Color(0, 0, 0, 0.4)
const SKUNK_LINE := 91
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/cribbage-table/"

var host = null
var page := ""  # the open sheet: help, menu, language, last or win; "" when none is
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open
var help_root: Control = null
var help_return: Control = null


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
	return page != ""


## One step back: the language list returns to the menu; any other sheet closes.
func back() -> void:
	if page == "language":
		open_menu(true)
	else:
		_close_and_return()


## A sheet as high as its content, and scrolling once that would pass most of the window.
func _sheet(id: String) -> VBoxContainer:
	close_sheets()
	page = id
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CREAM, 18, MAPLE_DEEP, 1, SHADOW, 24, Vector2(0, 8), Vector4(18, 16, 10, 16)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 10)
	inset.add_theme_constant_override("margin_bottom", 4)  # room for a button's lower edge and focus ring
	inset.add_theme_constant_override("margin_right" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_left", 3)
	sc.add_child(inset)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_child(v)
	var fit := func() -> void:
		if not is_instance_valid(host) or not is_instance_valid(sc):
			return  # closed before the next frame
		var room: float = host.get_viewport_rect().size.y
		sc.custom_minimum_size.y = minf(inset.get_combined_minimum_size().y, minf(room * 0.86, maxf(room * 0.72, 660.0)))
	inset.minimum_size_changed.connect(fit)
	fit.call_deferred()
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if primary else MAPLE_PALE
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else MAPLE_DEEP, 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"disabled": Look.box(CREAM, 12, MAPLE_DEEP, 1), "ink_disabled": SOFT_INK,
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	parent.add_child(b)
	return b


func _close_and_return() -> void:
	var back_to := help_return
	help_return = null
	close_sheets()
	if back_to != null and is_instance_valid(back_to) and back_to.is_inside_tree():
		back_to.grab_focus()


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.hud.help_btn
	var v := _sheet("help")
	help_root = v
	v.name = "HelpSheet"
	Look.label(v, I18n.t("How to play"), host.f_title, 28, INK)
	_step(v, 1, I18n.t("Six cards each. Throw two into the crib, an extra hand that counts for the dealer."), cards_row([[4, false], [17, false], [9, false], [35, false], [40, true], [25, true]], 42))
	_step(v, 2, I18n.t("Play cards in turn. The count never passes 31. Fifteen, 31, pairs and runs score at once."), cards_row([[6, false], [33, true]], 42))
	_step(v, 3, I18n.t("Then every hand is counted with the starter. The first to reach 121 wins at once."), cards_row([[4, true], [30, false], [31, false], [22, true], [45, false]], 42))
	Look.label(v, I18n.t("What scores"), host.f_title, 22, INK)
	for line in [["Cards that add up to fifteen", "2"], ["A pair, three or four of a kind", "2 · 6 · 12"], ["A run of three or more, for each card", "1"],
			["Four or five cards of one suit", "4 · 5"], ["The jack of the starter's suit", "1"], ["A jack as the starter, for the dealer", "2"],
			["Exactly 31 in the play", "2"], ["The last card before 31", "1"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		Look.label(row, I18n.t(line[0]), host.f_ui, 18, INK)
		var n := Look.label(row, line[1], host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		n.size_flags_horizontal = Control.SIZE_SHRINK_END
		n.text_direction = Control.TEXT_DIRECTION_LTR
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _pegs(), I18n.t("Round pegs: you. Square: the computer. Hollow: the score before."))
	_key(v, Marks.Peg.new(1), I18n.t("A peg beside the crib: whose crib it is"))
	_key(v, mini_card(30, true), I18n.t("Gold edge: chosen, or scoring now"))
	_key(v, mini_card(12, false, true), I18n.t("Faded: it would pass 31"))
	_key(v, Marks.Icon.new("undo", INK), I18n.t("Arrow: take back your last card in the play"))
	_key(v, Marks.Icon.new("hint", INK), I18n.t("Lamp: a hint"))
	_key(v, Marks.Icon.new("last", INK), I18n.t("Card and lines: the last hand and your throw"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t("No hint used this hand yet."), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	focus_later(button(v, I18n.t("Close"), _close_and_return, true))


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, CRANBERRY)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)  # lifted cards rise above their row
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		col.add_child(art)


func mini_card(c: int, lifted: bool = false, dimmed: bool = false, w: float = 42.0) -> CardFace:
	var f := CardFace.new()
	f.show_card(c, host.look)
	f.custom_minimum_size = Vector2(w, w * 1.4)
	f.lifted = lifted
	f.dimmed = dimmed
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## A row of small cards: [[card, lifted], ...].
func cards_row(cards: Array, w: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 4)
	for pair in cards:
		row.add_child(mini_card(pair[0], pair[1], false, w))
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := Look.label(row, text, host.f_ui, 18, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _pegs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	for peg in [Marks.Peg.new(0), Marks.Peg.new(1), Marks.Peg.new(0, true)]:
		row.add_child(peg)
	return row


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.hud.menu_btn
	var v := _sheet("menu")
	Look.label(v, "Cribbage Table", host.f_title, 28, INK)
	var record: Dictionary = host.record()
	if record["played"] > 0:
		Look.label(v, I18n.t("Games %d · won %d · best hand %d") % [record["played"], record["won"], record["best"]], host.f_ui_bold, 18, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	button(row, I18n.t("New game"), func() -> void:
		close_sheets()
		host.restart())
	button(row, I18n.t("Replay tips"), func() -> void:
		host.coach_step = 0
		host.news = []
		close_sheets()
		host.persist()
		host.render())
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	v.add_child(_switch("FourColourToggle", I18n.t("Four-colour suits"), host.four_colour, func(on: bool) -> void:
		host.four_colour = on
		host.look["four_color"] = on
		for f in host.faces.values():
			(f as CardFace).queue_redraw()
		host.persist()))
	v.add_child(_switch("TeachToggle", I18n.t("A hint at every turn"), host.teach, func(on: bool) -> void:
		host.teach = on
		host.persist()
		host.render()))
	Feedback.attach_toggles(host)
	_localize_kit(v)
	Look.label(v, I18n.t("Language"), host.f_title, 20, INK)
	var lang_btn := button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	if focus_language:
		focus_later(lang_btn)
	Look.label(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	button(v, I18n.t("Close"), _close_and_return, true)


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
	# Every state: a switched-on label fell back to the theme's white and vanished on the sheet.
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long labels wrap instead of pushing the sheet off screen
	Look.dress_switch(b, COBALT, MAPLE_DEEP, CREAM)
	b.toggled.connect(cb)
	return b


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.lang)


## Every language the game ships, each written in its own script, plus "Device language".
## Picking one rebuilds the screen in that language and reopens the menu.
func open_languages() -> void:
	help_return = host.hud.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title], true)
	var v := _sheet("language")
	v.name = "LanguageSheet"
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
	var chosen := _choice(v, I18n.t("Device language"), host.lang == "", "")
	chosen.name = "LangDevice"
	for p in I18n.offered():
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		if host.lang == p[0]:
			chosen = b
	button(v, I18n.t("Back"), func() -> void: open_menu(true))
	focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.accessibility_name = (I18n.t("%s, selected") if on else "%s") % text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fill := GOLD if on else MAPLE_PALE
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if on else MAPLE_DEEP, 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	if on:
		b.add_child(Marks.Tick.new(INK))
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu(true)
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── last hand and end of the match ──────────────────────────────────────────
## Not while a hand is being counted: the sheet would give its total away.
func can_open_last_hand() -> bool:
	return not host.last_hand.is_empty() and (host.phase != "counted" or host.count_index >= host.count_steps.size())


func open_last_hand() -> void:
	if not can_open_last_hand():
		return
	help_return = host.hud.last_btn
	LastHandSheet.build(self, _sheet("last"), host.last_hand)


func show_win() -> void:
	var w: int = host.winner()
	if w < 0:
		return
	var v := _sheet("win")
	Look.label(v, I18n.t("You won") if w == 0 else I18n.t("Computer won"), host.f_title, 32, INK, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, "%d–%d" % [host.scores[w], host.scores[1 - w]], host.f_num, 42, COBALT if w == 0 else CRANBERRY, HORIZONTAL_ALIGNMENT_CENTER)
	if host.scores[1 - w] < SKUNK_LINE:
		Look.label(v, I18n.t("A skunk: the other side stayed under 91."), host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if host.matches_played > 0:
		Look.label(v, I18n.t("Games %d · won %d · best hand %d") % [host.matches_played, host.matches_won, host.best_hand], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.restart(), true))
	if not host.count_steps.is_empty():  # a match that ends in the play has no last hand of its own
		button(v, I18n.t("Last hand"), open_last_hand).name = "LastHandButton"
	button(v, I18n.t("View the table"), close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [COBALT, GOLD, CREAM, CRANBERRY])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
