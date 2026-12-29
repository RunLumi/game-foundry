extends RefCounted
## Gin Rummy Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, how the deal is kept fair, and "Why?" for the last hint), the menu with the
## computer's level, the language list, and the end-of-hand sheet.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/card.gd")
const Marks = preload("res://scripts/marks.gd")
const Talk = preload("res://scripts/talk.gd")
const I18n = preload("res://scripts/i18n.gd")
const MeldMark = preload("res://scripts/meld_mark.gd")
const Board = preload("res://scripts/board.gd")

const CREAM := Color("#FAF3E4")
const INK := Color("#241018")
const SOFT_INK := Color("#5A3B45")
const BURGUNDY := Color("#6B1D3A")
const BRASS := Color("#D9A441")
const BRASS_EDGE := Color("#7C5A14")
const LINE := Color("#E2CFC4")
const FELT := Color("#4A1426")
const SLOT_EDGE := Color("#D69AA7")
const SHADOW := Color(0, 0, 0, 0.4)
const PALE := Color("#EDE0D3")
const PALE_EDGE := Color("#A98A80")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/gin-rummy-table/"
const MINI := Vector2(38, 54)
const TINY := Vector2(32, 45)

var host = null
var page := ""  # the open sheet: help, menu, language or end; "" when none is
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open
var help_root: Control = null
var names_font: Font = null
var result_seen := false  # the result of the finished hand has been on the screen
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
func _sheet(id: String, frac: float = 0.86) -> VBoxContainer:
	close_sheets()
	page = id
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.0, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(CREAM, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(17, 18, 8, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var rtl := I18n.direction() == Control.LAYOUT_DIRECTION_RTL
	var inset := MarginContainer.new()  # keeps buttons clear of the scroll bar
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if rtl else "margin_right", 12)
	inset.add_theme_constant_override("margin_right" if rtl else "margin_left", 3)
	inset.add_theme_constant_override("margin_bottom", 5)  # a button's lower edge and focus ring
	sc.add_child(inset)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_child(v)
	var fit := func() -> void:
		if is_instance_valid(host) and is_instance_valid(sc):
			sc.custom_minimum_size.y = minf(inset.get_combined_minimum_size().y, host.get_viewport_rect().size.y * frac - 36.0)
	inset.minimum_size_changed.connect(fit)
	fit.call_deferred()
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := BRASS if primary else PALE
	Look.dress(b, {"normal": Look.key(fill, 12, BRASS_EDGE if primary else PALE_EDGE, 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, BRASS_EDGE, 1),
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
	if host.st["phase"] == "over" and not result_seen:
		show_hand_end()  # the hand ended behind another sheet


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
	_step(v, 1, I18n.t("Each turn, draw one card, then discard one. Draw from the stock or take the top discard."), _illus_turn())
	_step(v, 2, I18n.t("Make groups. A set is three or four of a kind. A run is three or more in a row, one suit."), _illus_groups())
	_step(v, 3, I18n.t("Knock when the cards outside groups total 10 or less. Gin means none. The lower total wins."), _illus_dead())
	_text(v, I18n.t("Gin scores 25 and the other hand's deadwood. An undercut scores 25 and the difference. First to 100 wins."), 18, SOFT_INK)
	_heading(v, I18n.t("Key"))
	_key(v, _mini_back(), I18n.t("Stock: tap to draw the top card"))
	_key(v, _mini(R.deal(1)["discard"][0]), I18n.t("Discard pile: tap to take the top card, or to discard"))
	_key(v, _mini(R.deal(1)["hands"][0][0], true), I18n.t("Lifted card: selected, then Discard or Knock"))
	_key(v, _mark("run"), I18n.t("Brass bar with steps: a run"))
	_key(v, _mark("set"), I18n.t("Sage bar with dots: a set"))
	_key(v, _dw_icon(), I18n.t("Deadwood: cards outside groups, fewer is better"))
	_key(v, _dw_icon(true), I18n.t("Brass frame: a discard lets you knock"))
	_key(v, _mini(R.deal(2)["hands"][0][3], true), I18n.t("Lit outline: where the hint points"))
	_key(v, Marks.Icon.new("undo", INK), I18n.t("Arrow: take back your draw"))
	_key(v, Marks.Icon.new("hint", INK), I18n.t("Lamp: a hint"))
	_heading(v, I18n.t("Is the deal fair?"))
	_text(v, I18n.t("The deck is shuffled the same way at every level. The computer never sees your cards or the stock."))
	_key(v, Marks.Icon.new("swap", INK), I18n.t("After a hand, play the same deal again with the computer's cards."))
	_heading(v, I18n.t("Why?"))
	var why := _text(v, host.why_text if host.why_text != "" else I18n.t("No hint used yet."))
	why.name = "WhyLabel"
	_focus_later(_button(v, I18n.t("Close"), _close_and_return, true))


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, BURGUNDY)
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


func _mini(c: int, lifted: bool = false, dims: Vector2 = MINI) -> CardFace:
	var f := CardFace.new()
	f.show_card(c, host.look)
	f.custom_minimum_size = dims
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.lifted = lifted
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _mini_back() -> CardFace:
	var f := _mini(0)
	f.face_down = true
	return f


func _row(sep: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR  # cards keep their order in every language
	row.add_theme_constant_override("separation", sep)
	return row


func _arrow() -> Control:
	var m := Marks.Icon.new("arrow", SOFT_INK)
	m.custom_minimum_size = Vector2(30, 30)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return m


func _illus_turn() -> Control:
	var row := _row(8)
	row.add_child(_mini_back())
	row.add_child(_arrow())
	row.add_child(_mini(c_of("7", 3)))
	row.add_child(_arrow())
	var out := _mini(c_of("K", 0))
	row.add_child(out)
	return row


func c_of(rank_code: String, suit_i: int) -> int:
	return suit_i * 13 + R.RANKS.find(rank_code)


func _group_art(codes: Array, kind: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var row := _row(4)
	for cd in codes:
		row.add_child(_mini(c_of(cd[0], cd[1])))
	col.add_child(row)
	var m := _mark(kind)
	m.custom_minimum_size = Vector2(row_width(codes.size()), 18)
	col.add_child(m)
	return col


func row_width(n: int) -> float:
	return n * MINI.x + (n - 1) * 4.0


func _illus_groups() -> Control:
	var row := _row(18)
	row.add_child(_group_art([["4", 2], ["5", 2], ["6", 2]], "run"))
	row.add_child(_group_art([["7", 0], ["7", 2], ["7", 3]], "set"))
	return row


func _illus_dead() -> Control:
	var row := _row(6)
	for cd in [["3", 0], ["4", 1], ["2", 3]]:
		row.add_child(_mini(c_of(cd[0], cd[1])))
	var eq := Look.label(null, "= 9", host.f_num, 28, BURGUNDY)
	eq.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq.autowrap_mode = TextServer.AUTOWRAP_OFF
	eq.custom_minimum_size = Vector2(70, 0)
	eq.text_direction = Control.TEXT_DIRECTION_LTR
	eq.accessibility_name = I18n.t("Deadwood %d") % 9
	row.add_child(eq)
	return row


func _mark(kind: String) -> MeldMark:
	var m := MeldMark.new()
	m.setup(kind, host.BRASS if kind == "run" else host.SAGE, host.INK, I18n.t("Run") if kind == "run" else I18n.t("Set"))
	m.custom_minimum_size = Vector2(56, 18)
	return m


func _dw_icon(cue: bool = false) -> Control:
	var i := Board._DeadwoodIcon.new(host)
	i.knock_cue = cue
	i.custom_minimum_size = Vector2(30, 28)
	var tint := ColorRect.new()
	tint.color = FELT
	tint.custom_minimum_size = Vector2(44, 40)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.position = Vector2(7, 6)
	i.size = Vector2(30, 28)
	tint.add_child(i)
	return tint


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.layout_direction = Control.LAYOUT_DIRECTION_INHERITED
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.menu_btn
	var v := _sheet("menu")
	Look.label(v, "Gin Rummy Table", host.f_num, 28, INK)
	_heading(v, I18n.t("Computer"), 20)
	_pick_row(v, "Level", [Talk.level_name(0), Talk.level_name(1), Talk.level_name(2)], host.level, func(i: int) -> void:
		host.level = i
		host.persist()
		host.render())
	var note := _text(v, Talk.level_note(host.level), 16, SOFT_INK)
	note.name = "LevelNote"
	_heading(v, I18n.t("Arrange your cards"), 20)
	_pick_row(v, "Sort", [I18n.t("Groups"), I18n.t("Suits"), I18n.t("Ranks")], host.SORTS.find(host.sort_by), func(i: int) -> void:
		host.sort_by = host.SORTS[i]
		host.persist()
		host.render())
	_button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game())
	_record(v)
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
	Feedback.attach_toggles(host)
	_localize_kit(v)
	_heading(v, I18n.t("Language"), 20)
	var lang_btn := _button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, SOFT_INK)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(v, I18n.t("Close"), _close_and_return, true)
	if focus_language:
		_focus_later(lang_btn)


## What has been played, and what was dealt: the averages show whether the cards are even.
func _record(v: Control) -> void:
	if host.games_played > 0:
		Look.label(v, I18n.t("Games won %d of %d") % [host.games_won, host.games_played], host.f_ui_bold, 18, INK)
	if host.hands_played > 0:
		Look.label(v, I18n.t("Hands won %d of %d · Gins %d") % [host.hands_won, host.hands_played, host.gins], host.f_ui_bold, 18, INK)
	var n: int = host.dealt[2]
	if n > 1:
		var l := _text(v, I18n.t("Average deadwood dealt in %d hands: you %d, computer %d") % [n, roundi(float(host.dealt[0]) / n), roundi(float(host.dealt[1]) / n)], 16, SOFT_INK)
		l.name = "DealtLabel"


## Up to three choices side by side, or below each other when a language needs the room.
func _pick_row(v: Control, id: String, names: Array, on: int, cb: Callable) -> void:
	var row := HFlowContainer.new()
	row.name = id + "Row"
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	for i in names.size():
		var b := Button.new()
		b.name = "%s%d" % [id, i]
		b.text = names[i]
		b.custom_minimum_size = Vector2(88, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_dress_pick(b, i == on)
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			cb.call(i)
			for k in names.size():
				_dress_pick(row.get_child(k), k == i)
			if id == "Level":
				(v.get_node("LevelNote") as Label).text = Talk.level_note(i))
		row.add_child(b)


## The chosen one is filled, framed and ticked, so it does not depend on colour.
func _dress_pick(b: Button, on: bool) -> void:
	var tick := 34.0 if on else 10.0
	var pad := Vector4(tick, 4, 10, 4) if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else Vector4(10, 4, tick, 4)
	var sb := Look.box(BRASS if on else PALE, 12, INK if on else PALE_EDGE, 2 if on else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": sb, "hover": sb, "pressed": sb, "focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.accessibility_name = I18n.t("%s, selected") % b.text if on else b.text
	for c in b.get_children():
		b.remove_child(c)
		c.queue_free()
	if on:
		b.add_child(Marks.Tick.new(INK))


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
	b.custom_minimum_size.y = 52
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, BURGUNDY, Color("#A89098"), CREAM)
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
	help_return = host.menu_btn
	# The names need fonts for every script. They get a font of their own: more fallbacks make every
	# line of a font higher, and the table behind this sheet would move.
	names_font = (host.f_ui_bold as Font).duplicate()
	I18n.attach_fallbacks([names_font], true)
	var v := _sheet("language")
	v.name = "LanguageSheet"
	_heading(v, I18n.t("Language"), 28)
	var chosen := _choice(v, I18n.t("Device language"), host.lang == "", "")
	chosen.name = "LangDevice"
	for p in I18n.offered():
		var b := _choice(v, p[1], host.lang == p[0], p[0])
		b.name = "Lang_" + p[0]
		if host.lang == p[0]:
			chosen = b
	_button(v, I18n.t("Back"), func() -> void: open_menu(true))
	_focus_later(chosen)


func _choice(v: Control, text: String, on: bool, code: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dress_pick(b, on)
	b.add_theme_font_override("font", names_font)
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		if on:
			open_menu(true)
		else:
			close_sheets()
			host.set_language(code))
	v.add_child(b)
	return b


# ── end of hand ─────────────────────────────────────────────────────────────
## One side of the table: its cards in groups, then loose cards, with its deadwood.
func _hand_row(v: VBoxContainer, who: String, melds: Array, laid: Array, dead: Array, dw: int) -> void:
	var cap := who + " · " + I18n.t("Deadwood %d") % dw
	var l := Look.label(v, cap, host.f_ui_bold, 16, SOFT_INK)
	l.accessibility_name = cap
	var row := _row(-9)
	row.accessibility_name = cap
	var first := true
	for m in melds:
		if not first:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(22, 1)
			row.add_child(sp)
		first = false
		for c in m["cards"]:
			row.add_child(_mini(c, false, TINY))
	var loose: Array = laid + dead
	if not loose.is_empty():
		if not first:
			var sp2 := Control.new()
			sp2.custom_minimum_size = Vector2(22, 1)
			row.add_child(sp2)
		for c in loose:
			var f := _mini(c, false, TINY)
			f.dimmed = c in dead
			row.add_child(f)
	v.add_child(row)


func show_hand_end() -> void:
	if host.st["phase"] != "over":
		return
	if is_open():
		result_seen = false
		return  # a sheet the player opened in the meantime stays; the result follows it
	result_seen = true
	var res: Dictionary = host.st["result"]
	var again: bool = not host.swap.is_empty()
	var mw: int = -1 if again else R.match_winner(host.scores)
	var v := _sheet("end", 0.95)
	Look.label(v, Talk.end_title(res, mw), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var winner: int = res.get("winner", -1)
	if again:
		_compare(v, res)
	else:
		if winner >= 0:
			var big := Look.label(v, "+%d" % res["points"], host.f_num, 40, BURGUNDY, HORIZONTAL_ALIGNMENT_CENTER)
			big.text_direction = Control.TEXT_DIRECTION_LTR  # "+28", also in Arabic
			big.accessibility_name = Talk.short_result(winner, res["points"])
		Look.label(v, "%s %d · %s %d" % [I18n.t("You"), host.scores[0], I18n.t("Computer"), host.scores[1]], host.f_ui_bold, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if res.has("k_melds"):
		var knocker: int = res["knocker"]
		var sides: Array = [I18n.t("You"), I18n.t("Computer")]
		var laid: Array = res["laid"]
		for who in 2:
			if who == knocker:
				_hand_row(v, sides[who], res["k_melds"], [], res["k_dead"], res["k_dw"])
			else:
				_hand_row(v, sides[who], res["d_melds"], laid, res["d_dead"], res["d_dw"])
		if not laid.is_empty():
			_text(v, (I18n.t("Cards you added to the computer's groups: %d") if knocker == 1 else I18n.t("Cards the computer added to your groups: %d")) % laid.size(), 16, SOFT_INK)
	var nx := _button(v, I18n.t("New game") if R.match_winner(host.scores) >= 0 else I18n.t("Next hand"), func() -> void:
		close_sheets()
		host.next_hand(), true)
	_focus_later(nx)
	if host.can_swap():
		var sw := _button(v, I18n.t("Play the computer's cards"), host.play_swapped)
		sw.name = "SwapButton"
		sw.accessibility_description = I18n.t("After a hand, play the same deal again with the computer's cards.")
	_button(v, I18n.t("View the table"), close_sheets)
	if winner == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [BURGUNDY, BRASS, CREAM])
	Feedback.play("solve" if winner == 0 else "chime", host)


## The same deal from both chairs, side by side. It does not count for the game.
func _compare(v: Control, res: Dictionary) -> void:
	for line in [[I18n.t("With your cards"), Talk.short_result(host.swap["winner"], host.swap["points"])],
			[I18n.t("With the computer's cards"), Talk.short_result(int(res.get("winner", -1)), int(res.get("points", 0)))]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		Look.label(row, line[0], host.f_ui, 18, INK)
		var got := Look.label(row, line[1], host.f_ui_bold, 20, BURGUNDY, HORIZONTAL_ALIGNMENT_RIGHT, false)
		got.size_flags_horizontal = Control.SIZE_SHRINK_END
	_text(v, I18n.t("This hand does not count for the game."), 16, SOFT_INK)


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
