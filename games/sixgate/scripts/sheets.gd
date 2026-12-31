extends RefCounted
## The sheets: help ("?"), menu, players, languages and the result. One at a time; opening a
## sheet moves focus into it and closing gives focus back.

const R = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Tick = preload("res://scripts/tick.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

const SEAT_WORDS := {"off": "Empty", "person": "Person", "easy": "Easy", "steady": "Steady", "sharp": "Sharp"}
const SPEED_WORDS := {"calm": "Calm", "brisk": "Brisk", "instant": "Instant"}
const LOOK_WORDS := {"auto": "Automatic", "day": "Daylight", "dusk": "Dusk"}

var host = null
var pal: Dictionary = {}
var help_root: Control = null
var help_return: Control = null
var resting := false  # the open sheet is the result, so closing it is a pause
var open_name := ""  # the node name of the open sheet, for Back
var confirm_return := ""  # the menu control to show again when a game is kept
var draft: Array = []  # the seats being chosen in the players sheet
## Opens a store link (the privacy policy, support). Tests replace it to capture the address.
var open_url: Callable = _open_outside


func _init(h) -> void:
	host = h
	pal = h.pal


static func _open_outside(address: String) -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(address)


func help_sheet() -> Control:
	return help_root


func close_sheets() -> void:
	var layer: Control = host.sheet_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	help_root = null
	resting = false
	open_name = ""
	host._fit_page()  # Larger text may have been switched in the menu


func close_and_return() -> void:
	var back := help_return
	var pause := resting
	help_return = null
	close_sheets()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus(not host.using_keys)
	host.render()  # Larger text may have been switched while the sheet was open
	if host.result_waiting:
		host.result_waiting = false
		show_result()
	elif pause:
		host.at_rest()


func _sheet(node_name: String, back: Control) -> VBoxContainer:
	close_sheets()
	help_return = back
	open_name = node_name
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	# Keyboard focus stays inside the sheet.
	host.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var dim := ColorRect.new()
	dim.color = pal["shade"]
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close_and_return())
	layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(pal["ground"], 18, pal["soft"], 2, Color(0, 0, 0, 0.35), 18, Vector2(0, 6), Vector4(18, 16, 18, 16)))
	layer.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	panel.add_child(sc)
	var v := VBoxContainer.new()
	v.name = node_name
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inset := MarginContainer.new()  # keeps the scroll bar off the buttons
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if host.is_layout_rtl() else "margin_right", 12)
	inset.add_child(v)
	sc.add_child(inset)
	# As tall as its content, up to the screen; no wider than is comfortable to read.
	var fit := func() -> void:
		if not is_instance_valid(panel) or not panel.is_inside_tree():
			return
		var room: Vector2 = layer.size - Vector2(20, 20)
		var width := minf(room.x, 560.0)
		var top: float = host.scroll.offset_top
		var height := minf(v.get_combined_minimum_size().y + 36.0, room.y - top)
		panel.size = Vector2(width, height)
		panel.position = Vector2((layer.size.x - width) / 2.0, layer.size.y - 10.0 - height + minf(0.0, host.scroll.offset_bottom))
	v.minimum_size_changed.connect(func() -> void: fit.call_deferred())
	layer.resized.connect(fit)
	panel.tree_exiting.connect(func() -> void:
		if layer.resized.is_connected(fit):
			layer.resized.disconnect(fit))
	fit.call_deferred()
	if not host.motion.reduced_motion and not host.instant:
		panel.modulate.a = 0.0
		host.create_tween().tween_property(panel, "modulate:a", 1.0, 0.16)
	return v


# ── parts ───────────────────────────────────────────────────────────────────
func _heading(v: Control, text: String, px: int = 20) -> Label:
	var l := Look.label(v, I18n.t(text), host.f_title, px, pal["ink"])
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _text(v: Control, text: String, px: int = 18) -> Label:
	var l := Look.label(v, text, host.f_ui, px, pal["ink"] if px >= 18 else pal["soft"])
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _button(parent: Node, text: String, action: Callable, primary: bool = false, on: bool = false) -> Button:
	var b: Button = host.ghost(text, text, 0)
	if on:
		b.icon = Tick.texture(pal["on_leaf"])
		b.add_theme_constant_override("h_separation", 8)
		b.accessibility_name = I18n.t("%s, selected") % text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Side by side, whole words decide the width and the row wraps; alone, the text wraps.
	if not parent is HFlowContainer:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary or on:
		var none := Color(0, 0, 0, 0)
		var pad := Vector4(12, 6, 12, 6)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, Look.box(pal["leaf"], 14, pal["ink"], 2, none, 0, Vector2.ZERO, pad))
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, pal["on_leaf"])
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
	parent.add_child(b)
	return b


func _row(v: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	return row


func _flow(v: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	return row


func _switch(v: Control, node_name: String, text: String, on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = I18n.t(text)
	b.button_pressed = on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, pal["ink"])
	var clear := Look.box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4))
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, clear)
	b.add_theme_stylebox_override("focus", Look.focus_ring(pal["ink"], 8))
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, pal["leaf"], pal["soft"], pal["ground"])
	b.toggled.connect(action)
	v.add_child(b)
	return b


## Focus a sheet's control once the sheet has its size. A sheet to read (`top`) stays at its
## first line. Lives here because a sheet can be replaced while this waits.
func _focus_later(b: Control, top: bool = false) -> void:
	for _i in 2:
		await host.get_tree().process_frame
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.grab_focus(not host.using_keys)
	await host.get_tree().process_frame
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var sc: Node = b.get_parent()
	while sc != null and not sc is ScrollContainer:
		sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).scroll_vertical = 0
		if not top:
			(sc as ScrollContainer).ensure_control_visible(b)


# ── help ────────────────────────────────────────────────────────────────────
func open_help() -> void:
	var v := _sheet("HelpSheet", host.help_btn)
	help_root = v
	if host.why_text != "":
		_why(v)
	_heading(v, "How to play", 26)
	_step(v, "1", "Roll the die. A six opens your gate, and you roll again.", "roll")
	_step(v, "2", "Move one token as far as the die shows. Land on another colour to send it back to its yard.", "move")
	_step(v, "3", "Stars and start squares are safe. Bring every token home with the exact roll to win.", "win")
	_heading(v, "Key")
	_key(v, "tokens", "Ring, bar, dot, diamond: the four sides")
	_key(v, "star", "Star: a safe square")
	_key(v, "gate", "Marked square by a gate: a start square, also safe")
	_key(v, "tiles", "Coloured tiles: that side's way home")
	_key(v, "middle", "Middle square: home")
	_key(v, "halo", "Halo: this token can move")
	_key(v, "land", "Line and ring: where it would land")
	_key(v, "capture", "Cross: it sends a token back to its yard")
	_key(v, "safe", "Star badge: it lands safe")
	_key(v, "house", "House: it gets home")
	_key(v, "enter", "Gate badge: it leaves the yard")
	_key(v, "block", "Two bars: it makes a block")
	_key(v, "plain", "Arrow head: a plain move")
	_key(v, "number", "Number: the same token on its card")
	_key(v, "trail", "Dashed arrow: another side's last move")
	_key(v, "hint", "Dashed ring: the hint")
	_key(v, "pips", "Pips by a name: tokens home")
	_key(v, "border", "Heavy border: this side is playing")
	_key(v, "ring", "Ring round the die: tap to roll")
	_key(v, "rolls", "Small dice: the latest rolls, newest first")
	_heading(v, "Dice record")
	_text(v, I18n.t("How often each face has come up for each side in this game. The dice do not know who rolls."), 16)
	var rec := _art("record", Vector2(0, 34.0 * (1 + host.st["active"].count(true)) + 4.0))
	rec.name = "DiceRecord"
	rec.host = host
	rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec.accessibility_name = HelpArt.record_words(host)
	v.add_child(rec)
	_heading(v, "Good to know")
	_text(v, I18n.t("Three sixes in a row lose the turn. Undo takes back your last move until the next roll, and the die stays the same."))
	if host.st["blocks"]:
		_text(v, I18n.t("Blocks are on: two tokens of one colour on a plain square cannot be passed or captured."))
	else:
		_text(v, I18n.t("Blocks are off: two tokens of one colour on a plain square are captured together."))
	if host.why_text == "":
		_why(v)
	var close := _button(v, I18n.t("Close"), close_and_return, true)
	close.name = "CloseButton"
	_focus_later(close, true)


func _why(v: Control) -> void:
	_heading(v, "Why?")
	var why := _text(v, host.why_text if host.why_text != "" else I18n.t("No hint used yet."))
	why.name = "WhyLabel"


func _art(kind: String, dims: Vector2, side: int = 0) -> HelpArt:
	var a := HelpArt.new()
	a.kind = kind
	a.side = side
	a.pal = pal
	a.font = host.f_num
	a.custom_minimum_size = dims
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _step(v: Control, number: String, text: String, kind: String) -> void:
	var row := _row(v)
	row.add_theme_constant_override("separation", 12)
	row.add_child(_art(kind, Vector2(104, 64)))
	var l := _text(row, number + ". " + I18n.t(text))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _key(v: Control, kind: String, text: String) -> void:
	var row := _row(v)
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = I18n.t(text)
	row.add_to_group("help_key")
	row.add_child(_art(kind, Vector2(104 if kind == "tokens" else 48, 40)))
	var l := _text(row, I18n.t(text))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	var v := _sheet("MenuSheet", host.menu_btn)
	_heading(v, "Menu", 26)
	_button(v, I18n.t("New game"), func() -> void: host.set_up({}, false, "NewGame"), true).name = "NewGame"
	_button(v, I18n.t("Players"), func() -> void: open_players()).name = "PlayersButton"
	_heading(v, "Game")
	# With no game in play the menu stays open, focused on the switch, behind the new game.
	_switch(v, "QuickToggle", "Quick game: two tokens each", host.data["quick"], func(on: bool) -> void: host.set_up({"quick": on}, false, "QuickToggle", true))
	_switch(v, "HeadToggle", "Start with one token out", host.data["head"], func(on: bool) -> void: host.set_up({"head": on}, false, "HeadToggle", true))
	_switch(v, "BlocksToggle", "Blocks: two of your tokens hold a square", host.data["blocks"], func(on: bool) -> void: host.set_up({"blocks": on}, false, "BlocksToggle", true))
	_text(v, I18n.t("Changing these starts a new game."), 16)
	_heading(v, "Pace")
	var pace := _flow(v)
	for speed in Palette.SPEEDS:
		_button(pace, I18n.t(SPEED_WORDS[speed]), func() -> void: _set_speed(speed), false, host.data["speed"] == speed).name = "Speed_" + speed
	_text(v, I18n.t("How fast the computer's turns are shown."), 16)
	_switch(v, "AutoToggle", "Move by itself when there is one choice", host.data["auto"], func(on: bool) -> void:
		host.data["auto"] = on
		host.persist())
	_records(v)
	_heading(v, "Settings")
	_switch(v, "ReduceMotionToggle", "Reduce motion", host.motion.reduced_motion, func(on: bool) -> void:
		host.motion.reduced_motion = on
		host.persist())
	Feedback.attach_toggles(host)
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	_nudge_switches(v)
	_heading(v, "Colours")
	var looks: HFlowContainer = null
	for look in Palette.LOOKS:
		if look == "day":
			looks = _flow(v)
		_button(v if look == "auto" else looks, I18n.t(LOOK_WORDS[look]), func() -> void: _set_look(look), false, host.data["look"] == look).name = "Look_" + look
	_heading(v, "Language")
	_button(v, _language_label(), open_languages).name = "LanguageButton"
	_backup(v)
	# Said only by builds that can send them; the switch above appears in the same builds.
	var stats: Node = Telemetry.instance()
	if stats != null and stats.available():
		_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16)
	_button(v, I18n.t("Privacy policy"), _open_link.bind(Palette.PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), _open_link.bind(Palette.SUPPORT_URL)).name = "SupportButton"
	var close := _button(v, I18n.t("Close"), close_and_return, true)
	close.name = "CloseButton"
	var target := v.find_child(refocus, true, false) if refocus != "" else null
	_focus_later(target if target != null else v.find_child("NewGame", true, false))


func _set_speed(speed: String) -> void:
	host.data["speed"] = speed
	host.persist()
	open_menu("Speed_" + speed)


## The store links open outside the game and leave the menu open behind them.
func _open_link(address: String) -> void:
	open_url.call(address)


func _records(v: Control) -> void:
	var r: Dictionary = host.data["records"]
	var lines: Array = []
	if int(r["solo_played"]) > 0:
		lines.append(record_line())
	if int(r["shared_played"]) > 0:
		lines.append(I18n.t("Games shared on this phone: %d.") % r["shared_played"])
	if not lines.is_empty():
		_heading(v, "Finished games")
		_text(v, "\n".join(lines)).name = "RecordLines"


func record_line() -> String:
	var r: Dictionary = host.data["records"]
	return I18n.t("Against the computer: won %d of %d.") % [r["solo_won"], r["solo_played"]]


# ── players ─────────────────────────────────────────────────────────────────
## Who sits where: each of the four yards is empty, a person, or a computer of three levels.
func open_players(refocus: String = "", keep_draft: bool = false) -> void:
	if not keep_draft:
		draft = host.data["seats"].duplicate()
	var v := _sheet("PlayersSheet", host.menu_btn)
	_heading(v, "Players", 26)
	for s in R.SIDES:
		var head := _row(v)
		head.add_theme_constant_override("separation", 10)
		head.add_child(_art("token", Vector2(34, 34), s))
		var title := _heading(head, Palette.MARK_WORDS[s])
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := _flow(v)
		for kind in Palette.SEATS:
			var node_name := "Seat%d_%s" % [s, kind]
			_button(row, I18n.t(SEAT_WORDS[kind]), func() -> void:
				draft[s] = kind
				open_players(node_name, true), false, draft[s] == kind).name = node_name
	var ok := Save.seats_ok(draft)
	_text(v, I18n.t("Easy moves at random, Steady captures when it can, Sharp also weighs the risk. Several people pass the phone.") if ok
		else I18n.t("Choose at least two sides, and at least one person."), 16).name = "PlayersLine"
	var start := _button(v, I18n.t("Start a new game"), func() -> void: host.set_up({"seats": draft.duplicate()}, false, "PlayersButton"), true)
	start.name = "PlayersStart"
	start.disabled = not ok
	_button(v, I18n.t("Back"), func() -> void: open_menu("PlayersButton")).name = "PlayersBack"
	var target := v.find_child(refocus, true, false) if refocus != "" else null
	_focus_later(target if target != null else start)


## A game in play is not thrown away by one tap. "Keep playing" shows the menu again with the
## control that was pressed in focus.
func confirm_restart(changes: Dictionary, refocus: String = "NewGame") -> void:
	var v := _sheet("RestartSheet", host.menu_btn)
	confirm_return = refocus
	_heading(v, "Start a new game?", 24)
	_text(v, I18n.t("The game you are playing ends here and is not counted."))
	_button(v, I18n.t("Start a new game"), func() -> void: host.set_up(changes, true)).name = "RestartYes"
	var keep := _button(v, I18n.t("Keep playing"), func() -> void: open_menu(refocus), true)
	keep.name = "RestartNo"
	_focus_later(keep)


## Shown only when the build can really send a local notification: one switch per kind.
func _nudge_switches(v: Control) -> void:
	if not Nudges.available():
		return
	var sch = host.nudges.scheduler
	_switch(v, "NudgeOpenToggle", "Remind me about an unfinished game", sch.consented and sch.is_type_enabled("open_gate"), func(on: bool) -> void:
		sch.set_consent(on or sch.is_type_enabled("one_short"))
		sch.set_type_enabled("open_gate", on))
	_switch(v, "NudgeShortToggle", "Tell me when a close game deserves a rematch", sch.consented and sch.is_type_enabled("one_short"), func(on: bool) -> void:
		sch.set_consent(on or sch.is_type_enabled("open_gate"))
		sch.set_type_enabled("one_short", on))


func _set_look(look: String) -> void:
	host.data["look"] = look
	host.persist()
	host.rebuild()
	host.sheets.open_menu("Look_" + look)


func _backup(v: Control) -> void:
	_heading(v, "Backup")
	var line := _text(v, I18n.t("Copy your game and finished games as text, or bring them back."), 16)
	line.name = "BackupLine"
	var row := _flow(v)
	_button(row, I18n.t("Copy"), func() -> void:
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			return
		DisplayServer.clipboard_set(Save.backup(host.data))
		line.text = I18n.t("Copied. Paste it somewhere safe.")).name = "BackupCopy"
	_button(row, I18n.t("Restore"), func() -> void: confirm_restore(_clipboard())).name = "BackupRestore"


func _clipboard() -> String:
	return DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""


## Replacing a game cannot be undone, so say what will happen first.
func confirm_restore(text: String) -> void:
	if Save.restore(text).is_empty():
		var line := host.sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Sixgate backup on the clipboard.")
		return
	var v := _sheet("RestoreSheet", host.menu_btn)
	_heading(v, "Restore this backup?", 24)
	_text(v, I18n.t("It replaces your game, your finished games and your settings."))
	_button(v, I18n.t("Restore"), func() -> void:
		if host.adopt_backup(text):
			host.sheets.close_sheets()).name = "RestoreYes"
	var keep := _button(v, I18n.t("Keep what I have"), func() -> void: open_menu("BackupRestore"), true)
	_focus_later(keep)


## Android's Back: the open sheet goes back the way its own button does. False when none is open.
func back() -> bool:
	if host.sheet_layer.get_child_count() == 0:
		return false
	match open_name:
		"LanguageSheet":
			open_menu("LanguageButton")
		"PlayersSheet":
			open_menu("PlayersButton")
		"RestartSheet":
			open_menu(confirm_return)
		"RestoreSheet":
			open_menu("BackupRestore")
		_:
			close_and_return()
	return true


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.data["lang"] == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.data["lang"])


func open_languages() -> void:
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num], true)
	var v := _sheet("LanguageSheet", host.menu_btn)
	_heading(v, "Language", 26)
	var chosen := _button(v, I18n.t("Device language"), func() -> void: _set_language(""), false, host.data["lang"] == "")
	for p in I18n.LANGS:
		var on: bool = host.data["lang"] == p[0]
		var b := _button(v, p[1], func() -> void: _set_language(p[0]), false, on)
		b.name = "Lang_" + p[0]
		if on:
			chosen = b
	_button(v, I18n.t("Close"), func() -> void: open_menu("LanguageButton"), true)
	_focus_later(chosen)


func _set_language(code: String) -> void:
	host.data["lang"] = code
	host.persist()
	host.rebuild()
	host.sheets.open_menu("LanguageButton")


# ── result ──────────────────────────────────────────────────────────────────
func show_result() -> void:
	if not R.is_over(host.st):
		return
	var v := _sheet("ResultSheet", host.menu_btn)
	resting = true
	var w := R.winner(host.st)
	var top := Look.label(v, host.result_text(), host.f_title, 32, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	top.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var why := Look.label(v, host.reason_text(), host.f_ui, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	why.name = "ReasonLine"
	why.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var row := _row(v)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for side in R.SIDES:
		if not host.st["active"][side]:
			continue
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var art := _art("token", Vector2(44, 44), side)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(art)
		Look.label(col, str(R.home_count(host.st, side)), host.f_num, 36, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
		var who := Look.label(col, host.side_name(side), host.f_ui_bold, 16, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER, false)
		who.clip_text = true
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if host.persons() == 1:
		var rec := Look.label(v, record_line(), host.f_ui, 18, pal["soft"], HORIZONTAL_ALIGNMENT_CENTER)
		rec.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var again := _button(v, I18n.t("Play again"), func() -> void:
		close_sheets()
		host.at_rest()
		host.new_game(), true)
	again.name = "PlayAgain"
	_button(v, I18n.t("See the board"), close_and_return)
	_focus_later(again)
	if host.is_person(w):
		host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [pal["side0"], pal["side2"], pal["leaf"]])
	else:
		Feedback.play("chime", host)
