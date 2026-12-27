extends RefCounted
## Spades Table sheets, drawn over the table: the "?" help sheet (rules in three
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
const INK := Color("#1E2629")
const SOFT_INK := Color("#46545A")
const US := Color("#1D6A85")
const THEM := Color("#A4502A")
const COPPER := Color("#D9894A")
const COPPER_EDGE := Color("#8E4F22")
const BRASS := Color("#F2C14E")
const LINE := Color("#C9D6D2")
const SHADOW := Color(0, 0, 0, 0.4)
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/spades-table/"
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
	var fill := COPPER if primary else Color("#E6EDEA")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if primary else Color("#8FA6A1"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, COPPER_EDGE, 1),
		"disabled": Look.box(IVORY, 12, LINE, 1), "ink_disabled": SOFT_INK,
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
	_step(v, 1, I18n.t("Bid the tricks you expect to win. Aces, kings and high spades win tricks. Nil means none, for 100."), _illus_bid())
	_step(v, 2, I18n.t("Follow the suit led. With none, play any card: a spade beats every other suit. Spades lead only after one is played."), _illus_trick())
	_step(v, 3, I18n.t("Your bid plus Partner's is the goal: 10 a trick. Extra tricks are bags; 10 bags cost 100. First to %d wins.") % host.target, null)
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _key_card(true, false), I18n.t("Gold edge: the card winning the trick so far"))
	_key(v, _key_card(false, true), I18n.t("Faded and lower: you can't play it now"))
	_key(v, _key_pips(3, 1), I18n.t("Rings: tricks bid. Filled: tricks won"))
	_key(v, _key_pips(2, 3), I18n.t("Red square: an extra trick, a bag"))
	_key(v, _key_pips(0, 0), I18n.t("Nil: aiming to win no tricks"))
	_key(v, Marks.Icon.new("undo", INK), I18n.t("Arrow: undo your last bid or card"))
	_key(v, Marks.Icon.new("hint", INK), I18n.t("Lamp: a hint"))
	_key(v, Marks.Icon.new("last", INK), I18n.t("Two cards: the last trick and who won it"))
	_key(v, _key_badge(false), I18n.t("Hollow spade: spades not broken yet"))
	_key(v, _key_badge(true), I18n.t("Filled spade: spades are broken"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	focus_later(button(v, I18n.t("Close"), _close_and_return, true))


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, COPPER_EDGE)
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


func mini_card(c: int, lifted: bool = false, dimmed: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.dimmed = dimmed
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _illus_bid() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for c in [51, 38, 24, 49]:
		row.add_child(mini_card(c))
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.custom_minimum_size = Vector2(70, 56)
	p.set_state(3, 0)
	row.add_child(p)
	return row


func _illus_trick() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# 9 of hearts led, queen of hearts, the three of spades wins, five of hearts.
	for pair in [[33, false], [36, false], [40, true], [29, false]]:
		row.add_child(mini_card(pair[0], pair[1]))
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


func _key_card(lifted: bool, dimmed: bool) -> Control:
	return mini_card(36, lifted, dimmed)


func _key_pips(bid: int, took: int) -> Control:
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.bad = Color("#B3261E")
	p.font = host.f_ui_bold
	p.custom_minimum_size = Vector2(62, 24)
	p.set_state(bid, took)
	return p


func _key_badge(on: bool) -> Control:
	var b := Hud.SpadeBadge.new()
	b.ink = INK
	b.lit = BRASS
	b.hollow = IVORY
	b.custom_minimum_size = Vector2(36, 36)
	b.set_broken(on)
	return b


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.hud.menu_btn
	var v := _sheet("menu")
	Look.label(v, I18n.t("Spades Table"), host.f_title, 28, INK)
	if host.games_played > 0:
		var tally := Look.label(v, I18n.t("Games %d · won %d · best hand %+d · Nils made %d") % [host.games_played, host.games_won, host.best_hand, host.nils_made], host.f_ui_bold, 18, INK)
		tally.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	v.add_child(_switch("ShortGameToggle", I18n.t("Short game: first to 300"), host.chosen_length() == 300, func(on: bool) -> void:
		host.set_length(300 if on else 500)
		say.call()))
	v.add_child(later)
	say.call()
	Feedback.attach_toggles(host)
	_localize_kit(v)
	Look.label(v, I18n.t("Language"), host.f_title, 20, INK)
	var lang_btn := button(v, _language_label(), open_languages)
	lang_btn.name = "LanguageButton"
	lang_btn.accessibility_name = I18n.t("Language: %s") % _language_label()
	if focus_language:
		focus_later(lang_btn)
	var ads := Look.label(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), host.f_ui, 16, SOFT_INK)
	ads.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	Look.dress_switch(b, US, Color("#9DB0AC"), IVORY)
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
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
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
	var fill := COPPER if on else Color("#E6EDEA")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if on else Color("#8FA6A1"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, COPPER_EDGE, 1),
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


# ── last trick ──────────────────────────────────────────────────────────────
## The four cards of the last trick collected, in play order, with the winner lifted.
func open_last_trick() -> void:
	if not host.can_peek():
		return
	help_return = host.hud.last_btn
	var v := _sheet("last")
	Look.label(v, I18n.t("Last trick"), host.f_title, 28, INK)
	var t: Dictionary = host.last_trick
	var cards: Array = t["cards"]
	var seats: Array = t["seats"]
	var winner: int = t["winner"]
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for i in cards.size():
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)
		var card := mini_card(cards[i], seats[i] == winner)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size = Vector2(56, 78)
		col.add_child(card)
		Look.label(col, host.seat_name(seats[i]), host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	Look.label(v, host.won_by(winner), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("Close"), _close_and_return, true))


## The line under a trick in the review: who won it.
func trick_line(t: Dictionary) -> String:
	return host.won_by(t["winner"])


## Page 0 is the deal and the bids; pages 1 to 13 are the tricks.
func open_review(at: int) -> void:
	if host.phase != "hand_end" or host.hand_log.is_empty():
		return
	help_return = host.hud.last_btn
	Review.build(self, _sheet("review"), at)


# ── hand end and game end ───────────────────────────────────────────────────
func show_hand(result: Dictionary, sound: bool = true) -> void:
	var v := _sheet("hand")
	var t0: bool = result["made"][0]
	var title := Look.label(v, I18n.t("Hand made") if t0 else I18n.t("Hand set"), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = I18n.t("Your team made its bid") if t0 else I18n.t("Your team was set")
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	for t in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(box)
		var col: Color = US if t == 0 else THEM
		Look.label(box, I18n.t("Us") if t == 0 else I18n.t("Them"), host.f_ui_bold, 18, col)
		for line in result["lines"][t]:
			# Right to left, a mark keeps the sign on the left of its number.
			var mark := "\u200e" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else ""
			var l := Look.label(box, "%s  %s%+d" % [line["text"], mark, line["pts"]], host.f_ui, 16, INK)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# In practice the score never moves, so there is no total to compare.
		if not host.practice:
			_totals(box, t, result["before"][t], host.scores[t], col)
	if host.practice:
		Look.label(v, I18n.t("Practice: the score stays."), host.f_ui_bold, 16, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("Next hand") if R.winner(host.scores, host.target) < 0 else I18n.t("See result"), host.next_hand, true))
	if not host.hand_log.is_empty():
		button(v, I18n.t("See how it was played"), func() -> void: open_review(0)).name = "ReviewButton"
		button(v, I18n.t("Play this deal again"), host.replay_deal).name = "ReplayButton"
	button(v, I18n.t("View the table"), close_sheets)
	if sound:
		Feedback.play("chime" if t0 else "error", host)


## The score before and after a hand, with a small arrow between the two numbers.
func _totals(box: VBoxContainer, t: int, before: int, after: int, col: Color) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END  # level with the other team's total
	row.accessibility_name = I18n.t("%s, %d to %d") % [I18n.t("Us") if t == 0 else I18n.t("Them"), before, after]
	box.add_child(row)
	Look.label(row, str(before), host.f_num, 26, col, HORIZONTAL_ALIGNMENT_CENTER, false).text_direction = Control.TEXT_DIRECTION_LTR
	var arrow := ScoreArrow.new()
	arrow.ink = INK
	row.add_child(arrow)
	Look.label(row, str(after), host.f_num, 26, col, HORIZONTAL_ALIGNMENT_CENTER, false).text_direction = Control.TEXT_DIRECTION_LTR


func show_win() -> void:
	var w := R.winner(host.scores, host.target)
	if w < 0:
		return
	var v := _sheet("win")
	var title := Look.label(v, I18n.t("You and Partner won") if w == 0 else I18n.t("West and East won"), host.f_title, 30, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, "%d–%d" % [host.scores[w], host.scores[1 - w]], host.f_num, 40, US if w == 0 else THEM, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	focus_later(button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game(), true))
	button(v, I18n.t("View the table"), close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.table.get_global_rect().get_center(), [US, BRASS, IVORY, COPPER])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


## A short arrow for the score change: a line and a head, INK, mirrored in right-to-left.
class ScoreArrow extends Control:
	var ink := Color.BLACK

	func _init() -> void:
		custom_minimum_size = Vector2(28, 20)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var mid := size.y * 0.5
		var flip := is_layout_rtl()
		var tail := _at(2.0, mid, flip)
		var tip := _at(26.0, mid, flip)
		draw_line(tail, tip, ink, 3.0, true)
		var head := PackedVector2Array([_at(19.0, mid - 7.0, flip), tip, _at(19.0, mid + 7.0, flip)])
		draw_colored_polygon(head, ink)

	func _at(x: float, y: float, flip: bool) -> Vector2:
		return Vector2(size.x - x if flip else x, y)
