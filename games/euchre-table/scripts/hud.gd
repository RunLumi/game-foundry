extends RefCounted
## Euchre Table heads-up display: header ("?" and Menu), team plaques with a ring
## per point to the target, seat chips with a ring per trick, the trump badge, the
## calling row (Order up / suit buttons / Pass / Alone), the status line and the
## action row (Undo, Hint, main key). Builds once; render() only updates. Reads
## the host's state; changes it only through the host's methods.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pips = preload("res://scripts/pips.gd")
const TableLayout = preload("res://scripts/table.gd")
const Marks = preload("res://scripts/marks.gd")
const I18n = preload("res://scripts/i18n.gd")

const FELT := Color("#1E2B45")
const ON_FELT := Color("#EAF1F7")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const US := Color("#1B5E8C")
const THEM := Color("#9A4A22")
const AMBER := Color("#E8A93C")
const AMBER_EDGE := Color("#8F5E10")
const PINE := Color("#2F7A5C")
const CHIP := Color("#2A3B5E")
const CARD_RED := Color("#B3261E")
const SHADOW := Color(0, 0, 0, 0.35)

var host = null
var built := false
var title: Label
var title_sub: Label
var help_btn: Button
var menu_btn: Button
var plaques: Array = []  # [{box, name, num, pips, stamp}]
var chips: Array = [null, null, null, null]  # per seat {box, name, pips}
var trump_badge: Control
var call_row: Control  # the call buttons; table.gd places them in one line or two
var call_lines: Array = []  # [suits or Order up, Pass and Alone]
var order_btn: Button
var pass_btn: Button
var alone_btn: Button
var suit_btns: Array = []  # four buttons, index = suit
var status: Label
var undo_btn: Button
var undo_icon: Marks.Icon
var hint_btn: Button
var hint_icon: Marks.Icon
var key_btn: Button
var last_btn: Button
var last_icon: LastTrickIcon


func _init(h) -> void:
	host = h


func _ghost_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(CHIP, 24, ON_FELT, 2), "pressed": Look.box(AMBER, 24, AMBER_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(AMBER, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, host.f_ui_bold, 18)
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	title = Look.label(titles, "Euchre Table", host.f_title, 26, ON_FELT)
	title.accessibility_name = "Euchre Table"
	title_sub = Look.label(titles, "", host.f_ui, 16, ON_FELT.darkened(0.1))
	help_btn = _ghost_button("?", I18n.t("Help"), 48)
	# Without fallbacks: a tall script (Burmese) would stretch the round button.
	help_btn.add_theme_font_override("font", Look.font("res://fonts/Literata-Variable.ttf", 700))
	help_btn.add_theme_font_size_override("font_size", 20)
	help_btn.pressed.connect(func() -> void:
		host.motion.press(help_btn)
		host.sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost_button("", I18n.t("Open menu"), 48)
	menu_btn.add_child(Marks.Icon.new("menu", ON_FELT))
	menu_btn.pressed.connect(func() -> void:
		host.motion.press(menu_btn)
		host.sheets.open_menu())
	row.add_child(menu_btn)


func build_scores(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	for t in 2:
		var col: Color = US if t == 0 else THEM
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", Look.box(IVORY, 12, col, 2, SHADOW, 6, Vector2(0, 3), Vector4(12, 4, 12, 6)))
		row.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		box.add_child(v)
		var mid := HBoxContainer.new()
		v.add_child(mid)
		var name_l := Look.label(mid, team_name(t), host.f_ui_bold, 16, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_clip_name(name_l)
		var stamp := Marks.Stamp.new()
		stamp.ink = col
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.visible = false
		mid.add_child(stamp)
		var num := Look.label(mid, "0", host.f_num, 30, col, HORIZONTAL_ALIGNMENT_RIGHT, false)
		num.size_flags_horizontal = Control.SIZE_SHRINK_END
		var pips := Pips.new()
		pips.ink = INK
		pips.fill = col
		pips.dot = 8.0
		pips.label = "points"
		pips.custom_minimum_size = Vector2(0, 14)
		v.add_child(pips)
		plaques.append({"box": box, "name": name_l, "num": num, "pips": pips, "stamp": stamp})


static func team_name(t: int) -> String:
	return I18n.t("Us") if t == 0 else I18n.t("Them")


## A long name ends in an ellipsis; its full form is what a screen reader says.
func _clip_name(l: Label) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.accessibility_name = l.text


func build_table(table: Control) -> void:
	var felt := Panel.new()
	felt.add_theme_stylebox_override("panel", Look.box(Color("#26375A"), 28, Color("#34496F"), 2, Color(0, 0, 0, 0.25), 10, Vector2(0, 4)))
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(felt)
	for s in [1, 2, 3]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.box(CHIP, 12, Color("#4A6491"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4)))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(TableLayout.CHIP_W, 0)
		table.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		box.add_child(v)
		var name_l := Look.label(v, host.seat_name(s), host.f_ui_bold, 16, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER, false)
		_clip_name(name_l)
		var pips := Pips.new()
		pips.ink = ON_FELT
		pips.fill = AMBER
		pips.dot = 8.0
		pips.label = "tricks"
		pips.custom_minimum_size = Vector2(0, 22)
		v.add_child(pips)
		chips[s] = {"box": box, "name": name_l, "pips": pips}
	trump_badge = TrumpBadge.new()
	trump_badge.lit = AMBER
	trump_badge.size = Vector2(44, 44)
	table.add_child(trump_badge)
	call_row = Control.new()
	call_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(call_row)
	call_lines = [HBoxContainer.new(), HBoxContainer.new()]
	for line in call_lines:
		line.add_theme_constant_override("separation", 6)
		call_row.add_child(line)
	order_btn = _call_button(I18n.t("Order up"), I18n.t("Order up"))
	order_btn.pressed.connect(func() -> void:
		host.motion.press(order_btn)
		host.order_up())
	call_lines[0].add_child(order_btn)
	for s in 4:
		var b := _call_button("", I18n.t("Name %s") % R.suit_word(s))
		b.custom_minimum_size.x = 52
		b.add_child(Marks.Suit.new(s, suit_ink(s), 26.0))
		b.pressed.connect(func() -> void:
			host.motion.press(b)
			host.name_suit(s))
		call_lines[0].add_child(b)
		suit_btns.append(b)
	pass_btn = _call_button(I18n.t("Pass"), I18n.t("Pass"))
	pass_btn.pressed.connect(func() -> void:
		host.motion.press(pass_btn)
		host.pass_call())
	call_lines[1].add_child(pass_btn)
	alone_btn = _call_button(I18n.t("Alone"), I18n.t("Go alone"))
	alone_btn.toggle_mode = true
	alone_btn.pressed.connect(func() -> void:
		host.motion.press(alone_btn)
		host.toggle_alone())
	call_lines[1].add_child(alone_btn)
	built = true


## The colour of a suit on ivory or amber, as on the cards.
func suit_ink(s: int) -> Color:
	if host.four_colour and s < 2:
		return host.CARD_GREEN if s == 0 else host.CARD_BLUE
	return CARD_RED if s in [1, 2] else INK


## The same on the felt.
func suit_light(s: int) -> Color:
	if host.four_colour and s < 2:
		return Color("#A9DDB4") if s == 0 else Color("#A8CBFF")
	return Color("#FF9A8F") if s in [1, 2] else ON_FELT


func recolour() -> void:
	for s in 4:
		var m: Marks.Suit = suit_btns[s].get_child(0)
		m.ink = suit_ink(s)
		m.queue_redraw()
	render()


func _call_button(text: String, a11y: String) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(64, 48)
	Look.dress(b, {"normal": Look.box(IVORY, 12, Color("#9DB0CF"), 1), "hover": Look.box(IVORY.lightened(0.05), 12, INK, 2),
		"pressed": Look.box(AMBER, 12, AMBER_EDGE, 2), "focus": Look.focus_ring(AMBER, 12), "ink": INK,
		"disabled": Look.box(Color("#3A4C73"), 12, Color("#3A4C73"), 1), "ink_disabled": ON_FELT}, host.f_ui_bold, 18)
	b.set_meta("dressed", [false, false])
	return b


## Only the frame changes, and only when it must: dressing a button anew would undo Larger text.
func _dress_call(b: Button, on: bool, suggested: bool) -> void:
	if b.get_meta("dressed") == [on, suggested]:
		return
	b.set_meta("dressed", [on, suggested])
	var edge := INK if suggested else (AMBER_EDGE if on else Color("#9DB0CF"))
	b.add_theme_stylebox_override("normal", Look.box(AMBER if on or suggested else IVORY, 12, edge, 3 if suggested or on else 1))


func build_status(page: VBoxContainer) -> void:
	status = Look.label(page, "", host.f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 30
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_name = I18n.t("Status")


func build_actions(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.custom_minimum_size.y = 60
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = _ghost_button("", I18n.t("Undo"), 52)
	undo_icon = Marks.Icon.new("undo", ON_FELT)
	undo_btn.add_child(undo_icon)
	undo_btn.pressed.connect(func() -> void:
		host.motion.press(undo_btn)
		host.undo())
	row.add_child(undo_btn)
	hint_btn = _ghost_button("", I18n.t("Hint"), 52)
	hint_icon = Marks.Icon.new("hint", ON_FELT)
	hint_btn.add_child(hint_icon)
	hint_btn.pressed.connect(func() -> void:
		host.motion.press(hint_btn)
		host.hint())
	row.add_child(hint_btn)
	last_btn = _ghost_button("", I18n.t("Last trick"), 52)
	last_icon = LastTrickIcon.new()
	last_btn.add_child(last_icon)
	last_btn.pressed.connect(func() -> void:
		host.motion.press(last_btn)
		if host.phase == "hand_end" and not host.hand_log.is_empty():
			host.sheets.open_review(host.hand_log["tricks"].size())
		else:
			host.sheets.open_last_trick())
	row.add_child(last_btn)
	key_btn = Button.new()
	key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a second line, never a wider row
	key_btn.custom_minimum_size = Vector2(0, 56)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(AMBER, 14, AMBER_EDGE, 4), "hover": Look.key(AMBER.lightened(0.08), 14, AMBER_EDGE, 4),
		"pressed": Look.box(AMBER_EDGE, 14, AMBER_EDGE, 1), "disabled": Look.box(Color("#3A4C73"), 14, Color("#3A4C73"), 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, host.f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		host.motion.press(key_btn)
		_on_key())
	row.add_child(key_btn)


func _on_key() -> void:
	match host.phase:
		"discard", "play":
			host.play_selected()
		"hand_end":
			host.next_hand()
		"finished":
			host.new_game()


func render() -> void:
	var phase: String = host.phase
	title_sub.text = I18n.t("Practice: the score stays.") if host.practice else I18n.t("Hand %d · to %d") % [host.hand_no, host.target]
	for t in 2:
		var p: Dictionary = plaques[t]
		(p["num"] as Label).text = str(host.scores[t])
		(p["num"] as Label).accessibility_name = I18n.t("%s score %d") % [team_name(t), host.scores[t]]
		(p["pips"] as Pips).set_state(host.target, mini(int(host.scores[t]), host.target))
	for s in [1, 2, 3]:
		var out: bool = not R.active(s, host.alone_seat) and host.phase in ["play", "trick", "hand_end"]
		if host.trump >= 0:
			(chips[s]["pips"] as Pips).mark_col = suit_light(host.trump)
		(chips[s]["pips"] as Pips).set_state(R.HAND_SIZE, host.tricks[s], host.trump if host.maker == s else -1, out)
	trump_badge.set_trump(host.trump, host.maker, host.alone_seat, suit_ink(host.trump) if host.trump >= 0 else INK)
	_render_calls()
	status.text = host.status_text()
	undo_btn.disabled = not host.can_undo()
	undo_icon.set_lit(not undo_btn.disabled)
	hint_btn.disabled = not host.can_hint()
	hint_icon.set_lit(not hint_btn.disabled)
	last_btn.disabled = not host.can_peek()
	last_icon.set_lit(not last_btn.disabled)
	key_btn.disabled = false
	key_btn.visible = not phase in ["call1", "call2"]
	match phase:
		"discard":
			key_btn.text = I18n.t("Discard")
			key_btn.disabled = host.selected < 0
		"play", "trick":
			key_btn.text = I18n.t("Play")
			key_btn.disabled = phase != "play" or host.turn != 0 or host.selected < 0
		"hand_end":
			key_btn.text = I18n.t("Next hand")
		"finished":
			key_btn.text = I18n.t("New game")
	key_btn.accessibility_name = key_btn.text


func _render_calls() -> void:
	var mine: bool = host.calling() and host.turn == 0
	call_row.visible = mine
	if not mine:
		return
	var r1: bool = host.phase == "call1"
	order_btn.visible = r1
	var h: Variant = host.hint_call
	_dress_call(order_btn, false, h is String and h == "order")
	for s in 4:
		var b: Button = suit_btns[s]
		b.visible = not r1 and s != R.suit(host.up)
		_dress_call(b, false, h is int and h == s)
	pass_btn.visible = not host.stuck()
	_dress_call(pass_btn, false, h is String and h == "pass")
	alone_btn.button_pressed = host.go_alone
	_dress_call(alone_btn, host.go_alone, false)


## The hand-end mark on each plaque: a tick for callers who made it, a cross for callers who
## were euchred, a star for the side that euchred them.
func stamp_hand(result: Dictionary) -> void:
	var mt: int = result["maker_team"]
	for t in 2:
		var st: Marks.Stamp = plaques[t]["stamp"]
		if t == mt:
			st.show_kind("set" if result["euchred"] else "made", (I18n.t("%s were euchred") if result["euchred"] else I18n.t("%s made it")) % team_name(t))
		elif result["euchred"]:
			st.show_kind("euchre", I18n.t("%s euchred the callers") % team_name(t))
		else:
			st.show_kind("", "")
		if st.visible and not host.motion.reduced_motion:
			host.motion.pop(st, 1.0)
	var good: bool = (mt == 0) != bool(result["euchred"])
	if not host.motion.reduced_motion and good:
		host.motion.sweep([plaques[0]["box"]], AMBER)


func clear_stamps() -> void:
	for p in plaques:
		(p["stamp"] as Marks.Stamp).show_kind("", "")


## Two overlapping card outlines: the "Last trick" icon. Drawn, not an image; the
## host sets ink (ON_FELT on the felt, INK on a sheet) and whether it is lit.
class LastTrickIcon:
	extends Control
	var ink := ON_FELT
	var lit := true
	var card := Vector2(18, 24)

	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_lit(on: bool) -> void:
		if on != lit:
			lit = on
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := ink if lit else ink.darkened(0.45)
		_card(c + Vector2(-4, -2), -0.2, col.darkened(0.35) if lit else col)
		_card(c + Vector2(4, 3), 0.16, col)

	func _card(center: Vector2, angle: float, col: Color) -> void:
		draw_set_transform(center, angle, Vector2.ONE)
		draw_style_box(Look.box(Color(0, 0, 0, 0), 4, col, 2), Rect2(-card * 0.5, card))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Round amber badge with the trump suit, shown once trump is named. A small "1" on it when one
## player goes alone.
class TrumpBadge:
	extends Control
	var lit := Color.YELLOW
	var ink := Color.BLACK
	var trump := -1
	var maker := -1
	var alone := -1

	func set_trump(t: int, m: int, a: int, col: Color) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = t >= 0
		trump = t
		maker = m
		alone = a
		ink = col
		if t >= 0:
			accessibility_name = I18n.t("Trump: %s") % R.suit_word(t)
			if a >= 0:
				accessibility_name += ", " + I18n.t("one player alone")
		tooltip_text = accessibility_name
		queue_redraw()

	func _draw() -> void:
		if trump < 0:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, lit, true, -1.0, true)
		Marks.suit_shape(self, trump, c, 24.0, ink)
		if alone >= 0:
			var at := c + Vector2(r - 4, -r + 4)
			draw_circle(at, 8.0, Color("#1C2230"), true, -1.0, true)
			draw_line(at + Vector2(0.5, -4), at + Vector2(0.5, 4), Color.WHITE, 2.0, true)
			draw_line(at + Vector2(0.5, -4), at + Vector2(-2, -2), Color.WHITE, 2.0, true)
