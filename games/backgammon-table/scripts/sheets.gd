extends RefCounted
## Backgammon Table sheets: the "?" help sheet (rules in three illustrated steps, a key to
## every mark, and "Why?" for the last hint), the menu and the end-of-game sheet.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/pieces.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const I18n = preload("res://scripts/i18n.gd")
const Record = preload("res://scripts/record.gd")
const ShareView = preload("res://scripts/share_view.gd")
const Signs = preload("res://scripts/signs.gd")
const TallyView = preload("res://scripts/tally_view.gd")

const PARCHMENT := Color("#F6EEDD")
const INK := Color("#2A1A12")
const SOFT_INK := Color("#5A4234")
const LEATHER := Color("#7A3F22")
const GOLD := Color("#E3B04B")
const GOLD_EDGE := Color("#7C5A14")
const LINE := Color("#E0D0B6")
const SHADOW := Color(0, 0, 0, 0.4)
const NO_HINT := "No hint used yet."

var host = null
var page := ""                  # the open sheet: "", help, menu, dice, language, result
var help_root: Control = null
var foot: VBoxContainer = null  # holds the open sheet's main key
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


## Android's Back: the lists return to the menu they came from, everything else closes.
func back() -> void:
	if page in ["dice", "language"]:
		open_menu()
	else:
		_close_and_return()


func _sheet(name: String, frac: float = 0.74, cap: float = 680.0) -> VBoxContainer:
	close_sheets()
	page = name
	var layer: Control = host.sheet_layer
	layer.layout_direction = I18n.direction()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.02, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(PARCHMENT, 18, LINE, 1, SHADOW, 24, Vector2(0, 8), Vector4(20, 18, 20, 18)))
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_bottom = -10
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)
	stack.add_child(sc)
	sc.add_child(v)
	# The main key stands below the text and never scrolls away.
	foot = VBoxContainer.new()
	stack.add_child(foot)
	# As tall as the text needs, up to the limit; then it scrolls.
	var limit := minf(host.get_viewport_rect().size.y * frac, cap) - 64.0
	var fit := func() -> void: sc.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, limit)
	v.minimum_size_changed.connect(fit)
	fit.call_deferred()
	if not host.motion.reduced_motion and host.is_inside_tree():
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := GOLD if primary else Color("#EADCC4")
	Look.dress(b, {"normal": Look.key(fill, 12, GOLD_EDGE if primary else Color("#A58A6C"), 3),
		"hover": Look.key(fill.lightened(0.08), 12, INK, 3), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 1),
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
	help_root = foot.get_parent()
	help_root.name = "HelpSheet"
	_heading(v, I18n.t("How to play"), 28)
	_step(v, 1, I18n.t("Roll two dice. Each die moves one checker that many points. Run up the left side, cross the top, come home bottom right."), _illus_dice())
	_step(v, 2, I18n.t("Land on an open point, one of yours, or a lone computer checker to hit it. Two or more computer checkers block the way."), _illus_hit())
	_step(v, 3, I18n.t("Bring all 15 checkers home, then bear them off. The first to bear off all 15 wins."), _illus_tray())
	_heading(v, I18n.t("Key"))
	for k in [["you", I18n.t("Your checker: solid")], ["cpu", I18n.t("Computer checker: ringed")],
			["many", I18n.t("Number badge: more checkers than fit")], ["lifted", I18n.t("Picked-up checker: gold ring")],
			["target", I18n.t("Gold diamond: where it can land")], ["star", I18n.t("Gold star: the hint")],
			["trail", I18n.t("Ring and diamond: where the computer moved")], ["bar", I18n.t("Bar: hit checkers wait here to re-enter")],
			["tray", I18n.t("Tray: borne-off checkers")]]:
		_key(v, _icon(k[0]), k[1])
	_key(v, _sign("hint"), I18n.t("Light bulb: a hint. It never plays for you"))
	_key(v, _sign("undo"), I18n.t("Arrow: takes back moves of this turn"))
	_heading(v, I18n.t("Why?"))
	var why := _text(v, host.why_text if host.why_text != "" else I18n.t(NO_HINT))
	why.name = "WhyLabel"
	_focus_later(_button(foot, I18n.t("Close"), _close_and_return, true))


func _sign(kind: String) -> Control:
	var s := Signs.new()
	s.kind = kind
	s.ink = INK
	s.custom_minimum_size = Vector2(48, 48)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _step(v: VBoxContainer, n: int, text: String, art: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var num := Look.label(row, str(n), host.f_num, 30, LEATHER)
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


func _icon(kind: String) -> Control:
	var i := P.Icon.new()
	i.setup(kind, host.look)
	return i


func _mini_die(v: int, mine: bool = true) -> DieFace:
	var d := DieFace.new()
	d.setup(v, host.look_you if mine else host.look_cpu)
	d.custom_minimum_size = Vector2(44, 44)
	d.focus_mode = Control.FOCUS_NONE
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d


func _illus_dice() -> Control:
	var row := _row(8)
	row.add_child(_mini_die(5))
	row.add_child(_mini_die(2))
	row.add_child(_arrow())
	var m := P.Mini.new()
	m.setup({"side": 0, "n": 2, "color": host.TEAL, "mark": "target"}, host.look)
	row.add_child(m)
	return row


func _illus_hit() -> Control:
	var row := _row(8)
	var a := P.Mini.new()
	a.setup({"side": 1, "n": 1, "color": host.RUST, "mark": "target"}, host.look)
	row.add_child(a)
	var b := P.Mini.new()
	b.setup({"side": 1, "n": 2, "color": host.TEAL, "mark": "block"}, host.look)
	row.add_child(b)
	return row


func _illus_tray() -> Control:
	var t := P.Tray.new()
	t.setup(15, host.look)
	return t


func _key(v: VBoxContainer, icon: Control, text: String) -> void:
	var row := _row(12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	v.add_child(row)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(76, 56)
	holder.add_child(icon)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(holder)
	var l := _text(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	help_return = host.menu_btn
	var v := _sheet("menu")
	_heading(v, "Backgammon Table", 28)
	if host.games_played > 0:
		_text(v, I18n.t("Games won: %d of %d") % [host.games_won, host.games_played])
	_text(v, _pips_text())
	if host.st["phase"] == "over":
		_button(v, I18n.t("What decided it"), show_game_end.bind(true)).name = "ResultAgain"
	_heading(v, I18n.t("Computer level"), 20)
	var seg := GridContainer.new()
	seg.columns = 2
	seg.add_theme_constant_override("h_separation", 8)
	seg.add_theme_constant_override("v_separation", 8)
	v.add_child(seg)
	var group := ButtonGroup.new()
	for i in AI.LEVELS.size():
		seg.add_child(_level_button(str(AI.LEVELS[i]), i, group))
	_button(v, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game())
	_button(v, I18n.t("Are the dice fair?"), open_dice)
	_button(v, I18n.t("Language: %s") % _language_name(host.lang), open_language)
	v.add_child(_switch("AutoMoveToggle", I18n.t("Move for me when only one move"), host.auto_move, func(on: bool) -> void:
		host.auto_move = on
		host.persist()))
	v.add_child(_switch("GammonToggle", I18n.t("Gammon counts double"), host.gammon_double, func(on: bool) -> void:
		host.gammon_double = on
		host.persist()))
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), host.reduced_motion, func(on: bool) -> void:
		host.reduced_motion = on
		host.motion.reduced_motion = on
		host.persist()))
	Feedback.attach_toggles(host)
	_text(v, I18n.t("One game wins. No doubling cube. With the gammon option on, a gammon or backgammon scores 2."), 16, SOFT_INK)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, SOFT_INK)
	_focus_later(_button(foot, I18n.t("Close"), _close_and_return, true))


func _pips_text() -> String:
	return I18n.t("Pips to go: you %d, computer %d") % R.pip_summary(host.st)


# ── languages ───────────────────────────────────────────────────────────────
func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


func open_language() -> void:
	help_return = host.menu_btn
	host.font_fallbacks(true)
	var v := _sheet("language")
	_heading(v, I18n.t("Language"), 28)
	_button(foot, I18n.t("Back"), open_menu, true)
	for code in [""] + I18n.offered().map(func(p: Array) -> String: return p[0]):
		var b := _button(v, _language_name(code), _pick_language.bind(code), host.lang == code)
		if host.lang == code:
			b.accessibility_name = b.text + ", " + I18n.t("chosen")
			_focus_later(b)


func _pick_language(code: String) -> void:
	host.set_language(code)
	host.relocalize()
	host.sheets.open_menu()


# ── the count of all dice ───────────────────────────────────────────────────
func open_dice() -> void:
	help_return = host.menu_btn
	var v := _sheet("dice")
	_heading(v, I18n.t("Are the dice fair?"), 28)
	_text(v, I18n.t("All dice of a game are fixed when it starts. Your moves, the level and Undo never change them, and the computer cannot see them early."))
	var you: Array = host.rolled[0]
	var cpu: Array = host.rolled[1]
	if int(you[6]) + int(cpu[6]) > 0:
		var tally := TallyView.new()
		tally.name = "TallyView"
		tally.setup(you.slice(0, 6), cpu.slice(0, 6), host.f_ui_bold, 16)
		tally.accessibility_name = "%s: %s. %s: %s." % [I18n.t("You"), _spoken(you), I18n.t("Computer"), _spoken(cpu)]
		v.add_child(tally)
		_legend(v, "you", I18n.t("You: %d throws, %d doubles") % [you[6], you[7]])
		_legend(v, "cpu", I18n.t("Computer: %d throws, %d doubles") % [cpu[6], cpu[7]])
		_text(v, I18n.t("The dashed line is one in six. Doubles should also be about one throw in six."))
		if int(you[6]) + int(cpu[6]) < 600:
			_text(v, I18n.t("With few throws the bars are uneven. They level out over many games."))
	_text(v, I18n.t("Counted: every throw after the opening one, in games that count, since version 1.1."), 16, SOFT_INK)
	_text(v, I18n.t("After a game you can play it again with the computer's dice and see for yourself."))
	_focus_later(_button(foot, I18n.t("Back"), open_menu, true))


func _spoken(counts: Array) -> String:
	var parts: Array = []
	for i in 6:
		parts.append("%d × %d" % [i + 1, counts[i]])
	return ", ".join(parts)


func _legend(v: VBoxContainer, icon: String, text: String) -> void:
	var row := _row(8)
	v.add_child(row)
	row.add_child(_icon(icon))
	_text(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _level_button(text: String, i: int, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.name = "Level" + text
	b.text = I18n.t(text)
	b.accessibility_name = b.text
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = host.level == i
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(b, {"normal": Look.box(Color("#EADCC4"), 12, Color("#A58A6C"), 2),
		"hover": Look.box(Color("#F2E6D0"), 12, INK, 2), "pressed": Look.box(GOLD, 12, GOLD_EDGE, 3),
		"focus": Look.focus_ring(INK, 12), "ink": INK}, host.f_ui_bold, 18)
	b.pressed.connect(func() -> void:
		host.level = i
		host.persist())
	return b


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	# The kit copies this switch for Sound, Vibration and text, whose labels are English keys.
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, LEATHER, Color("#A89480"), PARCHMENT)
	b.toggled.connect(cb)
	return b


# ── end of game ─────────────────────────────────────────────────────────────
## `again`: opened from the menu, without the sound and the celebration.
func show_game_end(again: bool = false) -> void:
	if host.st["phase"] != "over":
		return
	var won: bool = int(host.st["result"]["winner"]) == 0
	help_return = host.menu_btn
	var v := _sheet("result", 0.92, 760.0)
	Look.label(v, host.result_line(), host.f_title, 28, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	if host.practice == "":
		_text(v, I18n.t("Score: you %d, computer %d") % host.scores).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_text(v, _practice_text(won)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var worst: Dictionary = host.rec.get("worst", {})
	if not (host.rec as Dictionary).is_empty():
		_what_decided(v)
	if not worst.is_empty():
		_text(v, I18n.t("Your costliest move gave away %d chances in 100.") % roundi(float(worst["loss"]) * 100.0))
		_button(v, I18n.t("Play on from that move"), host.go_back).name = "GoBack"
	if not host.exchanged:
		_button(v, I18n.t("Play it with the computer's dice"), host.swap_sides).name = "SwapSides"
	_button(v, I18n.t("View the board"), _close_and_return)
	_focus_later(_button(foot, I18n.t("New game"), func() -> void:
		close_sheets()
		host.new_game(), true))
	if again:
		return
	if won and not host.motion.reduced_motion:
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [host.TEAL, host.RUST, host.GOLD, host.BONE])
	Feedback.play("solve" if won else "chime", host)


## A practice game's one line: what came out, and that it does not count.
func _practice_text(won: bool) -> String:
	if host.practice != "swap":
		return I18n.t("Practice from an earlier turn. It does not count.")
	if host.first_won:
		return I18n.t("You won with both sides of the dice.") if won else I18n.t("This time the computer won with your dice.")
	return I18n.t("With the computer's dice you win.") if won else I18n.t("The computer won with both sides of the dice.")


func _what_decided(v: VBoxContainer) -> void:
	_heading(v, I18n.t("What decided it"), 20)
	var n: Array = Record.shares(host.rec)
	var names := [I18n.t("The dice"), I18n.t("Your moves"), I18n.t("Computer's moves")]
	var grid := GridContainer.new()
	grid.name = "WhatDecided"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for i in 3:
		var l := _text(grid, names[i])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = 1.5
		var bar := ShareView.new()
		bar.setup(n[i])
		bar.accessibility_name = "%s: %+d" % [names[i], n[i]]
		grid.add_child(bar)
		var num := Look.label(grid, _signed(n[i]), host.f_num, 22, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		num.size_flags_horizontal = Control.SIZE_SHRINK_END
		num.custom_minimum_size.x = 44
		num.text_direction = Control.TEXT_DIRECTION_LTR
	_text(v, I18n.t("Your chances out of 100, as the computer judges them. You start at 50; a win ends at 100, a loss at 0."), 16, SOFT_INK)


static func _signed(n: int) -> String:
	return "+%d" % n if n > 0 else ("−%d" % -n if n < 0 else "0")


## Focuses a sheet button on the next frame, if the sheet is still open.
func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()
