extends RefCounted
## Hearts Table sheets, drawn over the table: the "?" help sheet (rules in three
## illustrated steps, a key to every mark, and "Why?" for the last hint), the menu, the
## language list, the last trick, the end-of-hand score and the game-won sheet. The hand
## review is review.gd. The host owns all state.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Pips = preload("res://scripts/pips.gd")
const Hud = preload("res://scripts/hud.gd")
const Marks = preload("res://scripts/marks.gd")
const Review = preload("res://scripts/review.gd")
const I18n = preload("res://scripts/i18n.gd")

const IVORY := Color("#FBF7EE")
const INK := Color("#2A1F24")
const SOFT_INK := Color("#5A4A50")
const ROSE := Color("#B3263F")
const PLUM := Color("#6B2D3E")
const KEY := Color("#E9A46A")
const KEY_EDGE := Color("#8A4A23")
const GOLD := Color("#F0C05A")
const GOLD_EDGE := Color("#9A7419")
const LINE := Color("#D9C9CF")
const SHADOW := Color(0, 0, 0, 0.4)
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/hearts-table/"
const NO_HINT := "No hint used this hand yet."

var host = null
var page := ""  # the open sheet: help, menu, language, last, review, hand or win; "" when none is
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


## One step back: the language list returns to the menu and the review to the score of the hand;
## any other sheet closes.
func back() -> void:
	match page:
		"language":
			open_menu(true)
		"review":
			show_hand(host.result, false)
		_:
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
	panel.add_theme_stylebox_override("panel", Look.box(IVORY, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(18, 16, 10, 16)))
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
	var fill := KEY if primary else Color("#F1E6E9")
	Look.dress(b, {"normal": Look.key(fill, 12, KEY_EDGE if primary else Color("#A88C96"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, KEY_EDGE, 1),
		"disabled": Look.box(IVORY, 12, LINE, 1), "ink_disabled": SOFT_INK,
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


# ── help ("?") ──────────────────────────────────────────────────────────────
func help_sheet() -> Control:
	return help_root


func open_help() -> void:
	help_return = host.hud.help_btn
	var v := _sheet("help")
	help_root = v
	v.name = "HelpSheet"
	_heading(v, "How to play", 28)
	_step(v, 1, "Before each hand, pass three cards: left, then right, then across, then keep.", _illus_pass())
	_step(v, 2, "Follow the suit led; its highest card wins. With none, play any card. The two of clubs starts.", _illus_trick())
	_step(v, 3, I18n.t("Each heart is 1 point and the queen of spades is 13. Take all 26 and everyone else gets 26. At %d, the lowest score wins.") % host.target, _illus_points())
	_heading(v, "Key", 22)
	_key(v, _key_card(true, false), "Gold edge: the card winning the trick so far, or a card picked to pass")
	_key(v, _key_card(false, true), "Faded and lower: you can't play it now")
	_key(v, _key_haul(3, false), "Hearts: points taken this hand")
	_key(v, _key_haul(0, true), "Q and spade: took the queen of spades, 13 points")
	_key(v, _key_lead(), "Gold border: the lowest score, winning now")
	_key(v, _key_arrow(R.LEFT), "Arrow: where your three cards go")
	_key(v, _key_arrow(R.HOLD), "Ring: keep your cards this hand")
	_key(v, _key_badge(false), "Hollow heart: hearts not broken yet")
	_key(v, _key_badge(true), "Filled heart: hearts are broken")
	_key(v, _key_moon(), "Moon: one player has every point so far.")
	_key(v, Marks.Icon.new("undo", INK), "Arrow: undo your last card")
	_key(v, Marks.Icon.new("hint", INK), "Lamp: a hint")
	_key(v, Marks.Icon.new("last", INK), "Two cards: the last trick and who won it")
	_heading(v, "Why?", 22)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	focus_later(button(v, I18n.t("Close"), _close_and_return, true))


func _heading(v: Control, text: String, size: int = 22) -> Label:
	return Look.label(v, I18n.t(text), host.f_title, size, INK)


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	text = I18n.t(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, ROSE)
	num.custom_minimum_size.x = 22
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Lifted mini-cards rise above their row; the gap keeps them off the last line of text.
	col.add_theme_constant_override("separation", 14)
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		col.add_child(art)


func mini_card(c: int, lifted: bool = false, dimmed: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.dimmed = dimmed
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _illus_pass() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [R.QUEEN_SPADES, 38, 24]:
		row.add_child(mini_card(c, true))
	row.add_child(_key_arrow(R.LEFT))
	return row


func _illus_trick() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# 5 of diamonds led, 9 of diamonds wins, a king of spades is off suit, 2 of diamonds.
	for pair in [[16, false], [20, true], [50, false], [13, false]]:
		row.add_child(mini_card(pair[0], pair[1]))
	return row


func _illus_points() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [38, 30, R.QUEEN_SPADES]:
		row.add_child(mini_card(c))
	row.add_child(_key_haul(2, true))
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	text = I18n.t(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(76, 60)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := Look.label(row, text, host.f_ui, 18, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _key_card(lifted: bool, dimmed: bool) -> Control:
	return mini_card(36, lifted, dimmed)


func _key_haul(hearts: int, queen: bool) -> Control:
	var p := Pips.new()
	p.ink = INK
	p.rose = ROSE
	p.font = host.f_ui_bold
	p.custom_minimum_size = Vector2(64, 38)
	p.set_state(hearts, queen)
	return p


func _key_lead() -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(IVORY, 10, Color("#C99A2E"), 3, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 2, 8, 2)))
	box.custom_minimum_size = Vector2(52, 40)
	Look.label(box, "12", host.f_num, 22, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	return box


func _key_arrow(dir: int) -> Control:
	var a := Hud.PassArrow.new()
	a.ink = INK
	a.lit = KEY_EDGE
	a.custom_minimum_size = Vector2(56, 56)
	a.set_dir(dir)
	return a


func _key_badge(on: bool) -> Control:
	var b := Hud.HeartBadge.new()
	b.ink = INK
	b.lit = GOLD
	b.hollow = IVORY
	b.custom_minimum_size = Vector2(36, 36)
	b.set_broken(on)
	return b


func _key_moon() -> Control:
	var m := Hud.MoonMark.new()
	m.ink = INK
	m.fill = PLUM
	m.custom_minimum_size = Vector2(36, 36)
	m.accessibility_name = I18n.t("Moon: may shoot the moon")
	return m


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.hud.menu_btn
	var v := _sheet("menu")
	Look.label(v, "Hearts Table", host.f_title, 28, INK)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d · clean hands %d · moons %d") % [host.games_played, host.games_won, host.clean_hands, host.moons], host.f_ui_bold, 18, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	button(row, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game())
	button(row, I18n.t("Replay tips"), func() -> void:
		host.coach_step = 0
		close_sheets()
		host.persist()
		host.render())
	if host.practice and host.phase != "hand_end":
		button(v, I18n.t("Leave practice"), host.next_hand).name = "LeavePractice"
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
	var later := Look.label(null, "", host.f_ui, 16, SOFT_INK)
	later.name = "LengthNote"
	var say := func() -> void:
		later.visible = host.next_target > 0
		later.text = I18n.t("From the next game. This one goes to %d.") % host.target
	v.add_child(_switch("ShortGameToggle", I18n.t("Short game: play to 50"), host.chosen_length() == 50, func(on: bool) -> void:
		host.set_length(50 if on else 100)
		say.call()))
	v.add_child(later)
	say.call()
	Feedback.attach_toggles(host)
	_localize_kit(v)
	var lang_btn := button(v, I18n.t("Language: %s") % _language_name(), open_languages)
	lang_btn.name = "LanguageRow"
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


# ── language ────────────────────────────────────────────────────────────────
func _language_name() -> String:
	return I18n.t("Device language") if host.lang == "" else I18n.name_of(host.lang)


## Every shipped language, each written in its own script. Picking one redraws the game in it.
func open_languages() -> void:
	help_return = host.hud.menu_btn
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet("language")
	v.name = "LanguageSheet"
	Look.label(v, I18n.t("Language"), host.f_title, 28, INK)
	var chosen: Button = null
	for pair in [["", I18n.t("Device language")]] + I18n.offered():
		var code: String = pair[0]
		var on: bool = host.lang == code
		var b := button(v, pair[1], func() -> void:
			if host.lang != code:
				host.set_language(code)
			host.sheets.open_menu(true), on)
		b.name = "Lang_" + code
		b.accessibility_name = I18n.t("%s, chosen") % pair[1] if on else str(pair[1])
		if on:
			chosen = b
			b.add_child(Marks.Tick.new(INK))
	button(v, I18n.t("Back"), func() -> void: open_menu(true))
	if chosen != null:
		focus_later(chosen)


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
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, PLUM, Color("#B9A3AB"), IVORY)
	b.toggled.connect(cb)
	return b


# ── last trick ──────────────────────────────────────────────────────────────
## The four cards of the last trick collected, in play order, with the winner lifted.
func open_last_trick() -> void:
	var t: Dictionary = host.last_trick()
	if t.is_empty():
		return
	help_return = host.hud.last_btn
	var v := _sheet("last")
	Look.label(v, I18n.t("Last trick"), host.f_title, 28, INK)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for i in 4:
		var seat: int = R.seat_of(t["leader"], i)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)
		var card := mini_card(t["cards"][i], seat == t["winner"])
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size = Vector2(56, 78)
		col.add_child(card)
		Look.label(col, host.seat_name(seat), host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, trick_line(t), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var close := button(v, I18n.t("Close"), _close_and_return, true)
	focus_later(close)


## "West took 5 points." or, with none, "West won the trick."
func trick_line(t: Dictionary) -> String:
	var pts := R.trick_points(t["cards"])
	if pts == 0:
		return host.won_by(t["winner"])
	return (I18n.t("%s took %d point.") if pts == 1 else I18n.t("%s took %d points.")) % [host.seat_name(t["winner"]), pts]


# ── hand end and game end ───────────────────────────────────────────────────
func _hand_title(result: Dictionary) -> String:
	var moon: int = result["moon"]
	if moon == 0:
		return I18n.t("You shot the moon")
	if moon > 0:
		return I18n.t("%s shot the moon") % R.seat_word(moon)
	var mine: int = result["taken"][0]
	if mine == 0:
		return I18n.t("A clean hand")
	return I18n.t("You took %d point") % mine if mine == 1 else I18n.t("You took %d points") % mine


func show_hand(result: Dictionary, sound: bool = true) -> void:
	var v := _sheet("hand")
	var title := Look.label(v, _hand_title(result), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	_standings(v, result["before"], result["delta"])
	if host.practice:
		Look.label(v, I18n.t("Practice: the score stays."), host.f_ui_bold, 16, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("Next hand") if R.winner(host.scores, host.target) < 0 else I18n.t("See result"), host.next_hand, true))
	if not host.hand_log.is_empty():
		button(v, I18n.t("See how it was played"), func() -> void: open_review(0)).name = "ReviewButton"
		button(v, I18n.t("Play this deal again"), host.replay_deal).name = "ReplayButton"
	button(v, I18n.t("View the table"), close_sheets)
	if sound:
		Feedback.play("chime" if int(result["delta"][0]) == 0 else "page", host)


## Page 0 is the deal and the passes; pages 1 to 13 are the tricks.
func open_review(at: int) -> void:
	if host.phase != "hand_end" or host.hand_log.is_empty():
		return
	help_return = host.hud.last_btn
	Review.build(self, _sheet("review"), at)


## One row per seat, lowest score first: place, name, this hand, total.
func _standings(v: VBoxContainer, before: Array, delta: Array) -> void:
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool:
		return int(host.scores[a]) < int(host.scores[b]) or (int(host.scores[a]) == int(host.scores[b]) and a < b))
	var places := R.places(host.scores)
	for s in order:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var pl := Look.label(row, str(places[s]), host.f_num, 22, SOFT_INK, HORIZONTAL_ALIGNMENT_LEFT, false)
		pl.custom_minimum_size.x = 22
		pl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var nm := Look.label(row, R.seat_word(s), host.f_ui_bold, 18, PLUM if s == 0 else INK, HORIZONTAL_ALIGNMENT_LEFT, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if delta.size() == 4:
			Look.label(row, "+%d" % int(delta[s]), host.f_ui_bold, 18, ROSE if int(delta[s]) > 0 else SOFT_INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		var tot := Look.label(row, str(host.scores[s]), host.f_num, 24, INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		tot.custom_minimum_size.x = 48
		row.accessibility_name = I18n.t("%s, place %d, %s%d points") % [R.seat_word(s), places[s],
			(I18n.t("took %d this hand, ") % int(delta[s])) if delta.size() == 4 else "", host.scores[s]]


func show_win() -> void:
	var w := R.winner(host.scores, host.target)
	if w < 0:
		return
	var v := _sheet("win")
	var title := Look.label(v, I18n.t("You won") if w == 0 else I18n.t("%s won") % R.seat_word(w), host.f_title, 32, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	_standings(v, host.scores, [])
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game(), true))
	button(v, I18n.t("View the table"), close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.table.get_global_rect().get_center(), [ROSE, GOLD, IVORY, KEY])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
