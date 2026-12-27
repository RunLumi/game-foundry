extends RefCounted
## Euchre Table sheets, drawn over the table: the "?" help sheet (rules in three
## illustrated steps, a key to every mark, and "Why?" for the last hint), the
## menu, the language list, the end-of-hand score and the game-won sheet. The hand review
## is review.gd. The host owns all state.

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
const INK := Color("#1C2230")
const SOFT_INK := Color("#455170")
const US := Color("#1B5E8C")
const THEM := Color("#9A4A22")
const COPPER := Color("#E8A93C")
const COPPER_EDGE := Color("#8F5E10")
const BRASS := Color("#E8A93C")
const LINE := Color("#C9D2E3")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used this hand yet."
const LEDGER_SHOWN := 12
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/euchre-table/"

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
	var fill := COPPER if primary else Color("#E5EAF3")
	Look.dress(b, {"normal": Look.key(fill, 12, COPPER_EDGE if primary else Color("#8A9BBE"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(BRASS, 12, COPPER_EDGE, 1),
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
	Look.label(v, I18n.t("How to play"), host.f_title, 28, INK)
	_step(v, 1, I18n.t("Order up to make the turned card's suit trump, or pass. If all pass, name another suit. If all pass again, the dealer must name one."), _illus_turn())
	_step(v, 2, I18n.t("Follow the suit led. Trump beats every other suit. The jack of trump (right bower) is highest, then the other jack of its colour (left bower)."), _illus_trick())
	_step(v, 3, I18n.t("The side that named trump needs 3 of 5 tricks for 1 point; all 5 is 2, or 4 if you go alone. Fewer than 3 is a euchre: 2 for the others. First to %d wins.") % host.target, null)
	Look.label(v, I18n.t("Key"), host.f_title, 22, INK)
	_key(v, _key_card(true, false), I18n.t("Gold edge: the card winning the trick so far"))
	_key(v, _key_card(false, true), I18n.t("Faded and lower: you can't play it now"))
	_key(v, _key_pips(5, 2, -1, false), I18n.t("Rings: tricks won, five in a hand"))
	_key(v, _key_pips(5, 1, 2, false), I18n.t("Suit before the rings: this player named trump"))
	_key(v, _key_pips(5, 0, -1, true), I18n.t("Dash: sitting out, partner is alone"))
	_key(v, _key_badge(2, -1), I18n.t("Amber disc: the trump suit"))
	_key(v, _key_badge(2, 0), I18n.t("Small 1: a player is going alone"))
	_key(v, _key_pips(10, 4, -1, false, "points"), I18n.t("Rings under the score: points to win"))
	_key(v, _key_stamp("made", US), I18n.t("Tick: they named trump and made it"))
	_key(v, _key_stamp("set", THEM), I18n.t("Cross: they named trump and were euchred"))
	_key(v, _key_stamp("euchre", US), I18n.t("Star: they euchred the callers"))
	_key(v, Marks.Icon.new("undo", INK), I18n.t("Arrow: undo your last call or card"))
	_key(v, Marks.Icon.new("hint", INK), I18n.t("Lamp: a hint"))
	_key(v, _key_last_trick(), I18n.t("Two cards: the last trick and who won it"))
	Look.label(v, I18n.t("Why?"), host.f_title, 22, INK)
	var why := Look.label(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT), host.f_ui, 18, INK)
	why.name = "WhyLabel"
	var close := button(v, I18n.t("Close"), _close_and_return, true)
	focus_later(close)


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
	row.add_child(col)
	var l := Look.label(col, text, host.f_ui, 18, INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if art != null:
		var room := MarginContainer.new()  # keeps the picture off the words
		room.add_theme_constant_override("margin_top", 8)
		room.add_child(art)
		col.add_child(room)


func mini_card(c: int, lifted: bool = false, dimmed: bool = false) -> CardFace:
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], host.look)
	f.custom_minimum_size = Vector2(40, 56)
	f.lifted = lifted
	f.dimmed = dimmed
	f.focus_mode = Control.FOCUS_NONE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## The turned card (jack of hearts) beside the badge that its suit becomes.
func _illus_turn() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(mini_card(R.card(2, R.JACK)))
	row.add_child(_key_badge(2, -1))
	return row


func _illus_trick() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# Hearts are trump. Clubs ace led, king of clubs, the nine of hearts (trump) wins, the ten of clubs.
	for pair in [[R.card(0, R.ACE), false], [R.card(0, 4), false], [R.card(2, 0), true], [R.card(0, 1), false]]:
		row.add_child(mini_card(pair[0], pair[1]))
	return row


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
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
	return mini_card(R.card(0, R.ACE), lifted, dimmed)


func _key_pips(total: int, took: int, mark: int, out: bool, noun: String = "tricks") -> Control:
	var p := Pips.new()
	p.ink = INK
	p.fill = US
	p.dot = 8.0
	p.label = noun
	p.mark_col = Color("#B3261E")
	p.custom_minimum_size = Vector2(110 if total == 10 else 76, 24)
	p.set_state(total, took, mark, out)
	return p


func _key_last_trick() -> Control:
	var icon := Hud.LastTrickIcon.new()
	icon.ink = INK
	return icon


func _key_badge(trump: int, alone: int) -> Control:
	var b := Hud.TrumpBadge.new()
	b.lit = BRASS
	b.custom_minimum_size = Vector2(44, 44)
	b.set_trump(trump, 0, alone, host.hud.suit_ink(trump))
	return b


func _key_stamp(kind: String, col: Color) -> Control:
	var s := Marks.Stamp.new()
	s.ink = col
	s.show_kind(kind, "")
	return s


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(focus_language: bool = false) -> void:
	help_return = host.hud.menu_btn
	var v := _sheet("menu")
	Look.label(v, "Euchre Table", host.f_title, 28, INK)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d · euchres %d · marches %d") % [host.games_played, host.games_won, host.euchres, host.marches], host.f_ui_bold, 18, INK)
	_ledger_section(v)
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
		host.hud.recolour()
		host.persist()))
	var later := Look.label(null, "", host.f_ui, 16, SOFT_INK)
	later.name = "LengthNote"
	var say := func() -> void:
		later.visible = host.next_target > 0
		later.text = I18n.t("From the next game. This one goes to %d.") % host.target
	v.add_child(_switch("ShortGameToggle", I18n.t("Short game: first to 5"), host.chosen_length() == 5, func(on: bool) -> void:
		host.set_length(5 if on else 10)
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


## This game: one line per finished hand, newest first, the last LEDGER_SHOWN only.
func _ledger_section(v: VBoxContainer) -> void:
	Look.label(v, I18n.t("This game"), host.f_ui_bold, 18, INK)
	if host.ledger.is_empty():
		Look.label(v, I18n.t("No hands yet."), host.f_ui, 16, INK)
		return
	var shown := 0
	for i in range(host.ledger.size() - 1, -1, -1):
		if shown >= LEDGER_SHOWN:
			break
		var l := Look.label(v, ledger_line(host.ledger[i]), host.f_ui, 16, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shown += 1


## "Hand 2 · spades · their call · Us +2": the trump, the caller and only the side that scored.
func ledger_line(e: Dictionary) -> String:
	var d: Array = e["delta"]
	var parts := PackedStringArray([I18n.t("Hand %d") % int(e["hand"]), R.suit_word(int(e["trump"]))])
	if int(e["maker_team"]) == 0:
		parts.append(I18n.t("our call, alone") if e["alone"] else I18n.t("our call"))
	else:
		parts.append(I18n.t("their call, alone") if e["alone"] else I18n.t("their call"))
	for t in 2:
		if int(d[t]) > 0:
			parts.append("%s %+d" % [Hud.team_name(t), int(d[t])])
	if int(d[1 - int(e["maker_team"])]) > 0:
		parts.append(I18n.t("euchre"))
	return " · ".join(parts)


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
	Look.dress_switch(b, US, Color("#9AA9C8"), IVORY)
	b.toggled.connect(cb)
	return b


# ── last trick ──────────────────────────────────────────────────────────────
## The four cards of the last trick collected, in play order, with the winner lifted.
func open_last_trick() -> void:
	if not host.can_peek():
		return
	help_return = host.hud.last_btn
	var v := _sheet("last")
	Look.label(v, I18n.t("Last trick"), host.f_title, 28, INK)
	var cards: Array = host.last_trick["cards"]
	var seats: Array = host.last_trick["seats"]
	var winner: int = host.last_trick["winner"]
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
	Look.label(v, won_by(winner), host.f_ui_bold, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var close := button(v, I18n.t("Close"), _close_and_return, true)
	focus_later(close)


func won_by(seat: int) -> String:
	return I18n.t("You won the trick.") if seat == 0 else I18n.t("%s won the trick.") % host.seat_name(seat)


# ── hand end, review and game end ───────────────────────────────────────────
func show_hand(result: Dictionary, sound: bool = true) -> void:
	var v := _sheet("hand")
	var mt: int = result["maker_team"]
	var good: bool = (mt == 0) != bool(result["euchred"])
	var head := I18n.t("Hand over")
	if result["euchred"]:
		head = I18n.t("Euchred!") if mt == 1 else I18n.t("You were euchred")
	elif result["march"] and mt == 0:
		head = I18n.t("March!")
	var title := Look.label(v, head, host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = head
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	for t in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(box)
		var col: Color = US if t == 0 else THEM
		Look.label(box, Hud.team_name(t), host.f_ui_bold, 18, col)
		for line in result["lines"][t]:
			Look.label(box, "%s  %+d" % [line["text"], line["pts"]] if int(line["pts"]) != 0 else str(line["text"]), host.f_ui, 16, INK)
		if not host.practice:
			Look.label(box, "%d → %d" % [result["before"][t], host.scores[t]], host.f_num, 26, col)
	if host.practice:
		Look.label(v, I18n.t("Practice: the score stays."), host.f_ui_bold, 16, SOFT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := button(v, I18n.t("Next hand") if R.winner(host.scores, host.target) < 0 else I18n.t("See result"), host.next_hand, true)
	focus_later(nx)
	if not host.hand_log.is_empty():
		button(v, I18n.t("See how it was played"), func() -> void: open_review(0)).name = "ReviewButton"
		button(v, I18n.t("Play this deal again"), host.replay_deal).name = "ReplayButton"
	button(v, I18n.t("View the table"), close_sheets)
	if sound:
		Feedback.play("chime" if good else "error", host)


## Page 0 is the deal and the calls; pages 1 to 5 are the tricks.
func open_review(at: int) -> void:
	if host.phase != "hand_end" or host.hand_log.is_empty():
		return
	help_return = host.hud.last_btn
	Review.build(self, _sheet("review"), at)


func show_win() -> void:
	var w := R.winner(host.scores, host.target)
	if w < 0:
		return
	var v := _sheet("win")
	var title := Look.label(v, I18n.t("You and Partner won") if w == 0 else I18n.t("West and East won"), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.accessibility_name = title.text
	Look.label(v, "%d–%d" % [host.scores[w], host.scores[1 - w]], host.f_num, 40, US if w == 0 else THEM, HORIZONTAL_ALIGNMENT_CENTER)
	if host.games_played > 0:
		Look.label(v, I18n.t("Games %d · won %d") % [host.games_played, host.games_won], host.f_ui, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var nx := button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game(), true)
	focus_later(nx)
	button(v, I18n.t("View the table"), close_sheets)
	if w == 0 and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.table.get_global_rect().get_center(), [US, BRASS, IVORY, COPPER])
		Feedback.play("solve", host)


## Focuses a sheet button on the next frame, if the sheet is still open.
func focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
