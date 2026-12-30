extends RefCounted
## The sheets: menu, languages, the result and the confirmations. One at a time; opening a sheet
## moves focus into it and closing gives focus back. Help is in help_sheet.gd, the small knots in
## position_shelf.gd. Shared parts (headings, switches, buttons) are here.

const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Tick = preload("res://scripts/tick.gd")
const HelpArt = preload("res://scripts/help_art.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const PositionShelf = preload("res://scripts/position_shelf.gd")
const Words = preload("res://scripts/words.gd")
const Screen = preload("res://scripts/screen.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

const HEAD_TEXT := {0: "None", 1: "No bishop", 2: "No rook", 3: "No rook or bishop"}
const FACE_TEXT := {"pictures": "Pictures", "letters": "Letters", "japanese": "Japanese"}
const LOOK_TEXT := {"auto": "Automatic", "day": "Day", "dusk": "Dusk"}
const ASKS_HEAD := ["fair", "steady", "sharp"]
## The least height of the link to the policy: what the telemetry kit gives its own link.
const PRIVACY_HEIGHT := 48.0

var host = null
var pal: Dictionary = {}
var help_root: Control = null
var help_return: Control = null
var resting := false  # the open sheet is the result, so closing it is a pause
var open_name := ""  # the node name of the open sheet, for Back
var confirm_return := ""  # the menu control to show again when a game is kept
## Opens a store link (the privacy policy, support). Tests replace it to capture the address.
var open_url: Callable = OS.shell_open


func _init(h) -> void:
	host = h
	pal = h.pal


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
	host.render()
	if host.result_waiting:
		host.result_waiting = false
		show_result()
	elif pause:
		host.at_rest()


## A sheet is a panel over a dim layer; its controls go in the returned column.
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
	panel.add_theme_stylebox_override("panel", Look.box(pal["ground"], 22, pal["soft"], 2, Color(0, 0, 0, 0.35), 18, Vector2(0, 6), Vector4(18, 16, 18, 16)))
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


# ── parts (shared with help_sheet.gd and position_shelf.gd) ─────────────────
## Headings are translated here; text() takes a string that is already translated.
func heading(v: Control, value: String, px: int = 20) -> Label:
	return Look.label(v, I18n.t(value), host.f_title, px, pal["ink"])


func text(v: Control, value: String, px: int = 18) -> Label:
	return Look.label(v, value, host.f_ui, px, pal["ink"] if px >= 18 else pal["soft"])


func button(parent: Node, label: String, action: Callable, primary: bool = false, on: bool = false, wraps: bool = true) -> Button:
	var b: Button = Screen.button(host, label, label, 56)
	if on:
		b.icon = Tick.texture(pal["on_leaf"])
		b.accessibility_name = I18n.t("%s, selected") % label
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Side by side, whole words decide the width and the row wraps; alone, the text wraps.
	if wraps and not parent is HFlowContainer and not parent is HBoxContainer:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary or on:
		Screen.stitch(b, true, pal)
		var none := Color(0, 0, 0, 0)
		var pad := Vector4(7, 6, 7, 6)
		b.add_theme_constant_override("h_separation", 8)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, Look.box(pal["leaf"], Screen.RADIUS, pal["ink"], 2, none, 0, Vector2.ZERO, pad))
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, pal["on_leaf"])
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
	parent.add_child(b)
	return b


func flow(v: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	return row


## Choices two by two, all the same width.
func pairs(v: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	return grid


func switch_row(v: Control, node_name: String, label: String, on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = label
	b.accessibility_name = I18n.t(label)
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
## first line.
func focus_later(b: Control, top: bool = false) -> void:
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


func open_help() -> void:
	HelpSheet.new(self).open()


func open_shelf() -> void:
	PositionShelf.new(self).open()


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	var v := _sheet("MenuSheet", host.menu_btn)
	heading(v, "Menu", 26)
	button(v, I18n.t("New game"), func() -> void: host.set_up({}, false, "NewGame"), not host.in_play()).name = "NewGame"
	button(v, I18n.t("Small knots"), open_shelf).name = "SmallKnots"
	_opponents(v)
	_tables(v)
	_heads(v)
	_pieces(v)
	_records(v)
	_settings(v)
	heading(v, "Colours")
	var looks := flow(v)
	for look in Palette.LOOKS:
		button(looks, I18n.t(LOOK_TEXT[look]), func() -> void: _set_look(look), false, host.data["look"] == look).name = "Look_" + look
	heading(v, "Language")
	button(v, _language_label(), open_languages).name = "LanguageButton"
	_backup(v)
	_privacy_lines(v)
	var policy := button(v, I18n.t("Privacy policy"), _open_link.bind(Palette.PRIVACY_URL))
	policy.name = "PrivacyButton"
	policy.custom_minimum_size.y = PRIVACY_HEIGHT
	button(v, I18n.t("Support"), _open_link.bind(Palette.SUPPORT_URL)).name = "SupportButton"
	var close := button(v, I18n.t("Close"), close_and_return, true)
	close.name = "CloseButton"
	var target := v.find_child(refocus, true, false) if refocus != "" else null
	focus_later(target if target != null else v.find_child("NewGame", true, false))


func _opponents(v: Control) -> void:
	heading(v, "Play against")
	var who := pairs(v)
	for level in Palette.NAMES.keys():
		var on: bool = not host.data["two"] and host.data["level"] == level
		button(who, Palette.NAMES[level], func() -> void: host.set_up({"level": level, "two": false}, false, "Level_" + level), false, on).name = "Level_" + level
	text(v, I18n.t("Mabel is a beginner. Hugo knows the moves. Arlo looks two moves ahead. Freya looks further."), 16)
	button(v, I18n.t("Two players, one phone"), func() -> void: host.set_up({"two": true}, false, "TwoPlayers"), false, host.data["two"]).name = "TwoPlayers"


func _tables(v: Control) -> void:
	heading(v, "Table")
	var row := flow(v)
	var small := bool(host.data["small"])
	button(row, I18n.t("Small, 5x5"), func() -> void: host.set_up({"small": true}, false, "Table_small"), false, small).name = "Table_small"
	button(row, I18n.t("Full, 9x9"), func() -> void: host.set_up({"small": false}, false, "Table_full"), false, not small).name = "Table_full"


func _heads(v: Control) -> void:
	heading(v, "Head start")
	var heads := pairs(v)
	for h in Palette.HEADS:
		var on_h: bool = int(host.data["head"]) == h
		button(heads, I18n.t(HEAD_TEXT[h]), func() -> void: host.set_up({"head": h}, false, "Head_%d" % h), false, on_h).name = "Head_%d" % h
	text(v, I18n.t("They start without these pieces and move first."), 16)


func _pieces(v: Control) -> void:
	heading(v, "Pieces")
	var faces := flow(v)
	for f in Palette.FACES:
		_face(faces, f)
	switch_row(v, "StitchesToggle", "Stitched moves", bool(host.data["stitches"]), func(on: bool) -> void:
		host.stitches = on
		host.data["stitches"] = on
		host.persist()
		host.render())


## One face choice: a drawn silver in that face, and its button below.
func _face(parent: Control, f: String) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var art := HelpArt.new()
	art.kind = "piece"
	art.v = 4
	art.pal = pal
	art.face = f
	art.font = host.f_jp if f == "japanese" else null
	art.custom_minimum_size = Vector2(64, 64)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	button(row, I18n.t(FACE_TEXT[f]), func() -> void: _set_face(f), false, host.face == f, false).name = "Face_" + f


func _settings(v: Control) -> void:
	heading(v, "Settings")
	switch_row(v, "ReduceMotionToggle", "Reduce motion", host.motion.reduced_motion, func(on: bool) -> void:
		host.motion.reduced_motion = on
		host.persist())
	Feedback.attach_toggles(host)
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	_nudge_switch(v)


## Said only by builds that can send anonymous statistics; the switch appears in the same builds.
func _privacy_lines(v: Control) -> void:
	var stats: Node = _telemetry()
	if stats != null and stats.available():
		text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16)


func _telemetry() -> Node:
	return host.get_node_or_null("/root/FoundryTelemetry")


func _records(v: Control) -> void:
	var lines: Array = []
	for level in Palette.NAMES.keys():
		var r: Dictionary = (host.data["records"] as Dictionary).get(level, {})
		if not r.is_empty():
			lines.append(record_line(level))
	if int(host.data["two_played"]) > 0:
		lines.append(I18n.t("Two-player games counted: %d.") % int(host.data["two_played"]))
	if not lines.is_empty():
		heading(v, "Counted games")
		text(v, "\n".join(lines)).name = "RecordLines"


func record_line(level: String) -> String:
	var r: Dictionary = (host.data["records"] as Dictionary).get(level, {})
	return I18n.t("Against %s: won %d of %d, drew %d.") % [Palette.NAMES[level], int(r.get("won", 0)), int(r.get("played", 0)), int(r.get("drawn", 0))]


## A game in play is not thrown away by one tap. "Keep playing" shows the menu again.
func confirm_restart(changes: Dictionary, refocus: String = "NewGame") -> void:
	var v := _sheet("RestartSheet", host.menu_btn)
	confirm_return = refocus
	heading(v, "Start a new game?", 24)
	text(v, I18n.t("The game you are playing ends here and is not counted."))
	button(v, I18n.t("Start a new game"), func() -> void: host.set_up(changes, true)).name = "RestartYes"
	var keep := button(v, I18n.t("Keep playing"), func() -> void: open_menu(refocus), true)
	keep.name = "RestartNo"
	focus_later(keep)


## Shown only when the build can really send a local notification.
func _nudge_switch(v: Control) -> void:
	if not Nudges.available():
		return
	switch_row(v, "NudgeToggle", "Remind me about an unfinished game", host.nudges.scheduler.consented, func(on: bool) -> void:
		host.nudges.scheduler.set_consent(on))


## Changing the face, the stitches or the look keeps the game: only the drawing changes.
func _set_face(f: String) -> void:
	host.face = f
	host.data["face"] = f
	host.persist()
	host.rebuild()
	host.sheets.open_menu("Face_" + f)


func _set_look(look: String) -> void:
	host.data["look"] = look
	host.persist()
	host.rebuild()
	host.sheets.open_menu("Look_" + look)


func _backup(v: Control) -> void:
	heading(v, "Backup")
	var line := text(v, I18n.t("Copy your game, small knots and counted games as text, or bring them back."), 16)
	line.name = "BackupLine"
	var row := flow(v)
	button(row, I18n.t("Copy"), func() -> void:
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			return
		DisplayServer.clipboard_set(Save.backup(host.data))
		line.text = I18n.t("Copied. Paste it somewhere safe.")).name = "BackupCopy"
	button(row, I18n.t("Restore"), func() -> void: confirm_restore(_clipboard())).name = "BackupRestore"


func _clipboard() -> String:
	return DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""


## Replacing a game cannot be undone, so say what will happen first.
func confirm_restore(value: String) -> void:
	if Save.restore(value).is_empty():
		var line := host.sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Turncoat Shogi backup on the clipboard.")
		return
	var v := _sheet("RestoreSheet", host.menu_btn)
	heading(v, "Restore this backup?", 24)
	text(v, I18n.t("It replaces your game, your counted games, your small knots and your settings."))
	button(v, I18n.t("Restore"), func() -> void:
		close_sheets()  # first: a finished game in the backup may bring its result sheet
		host.adopt_backup(value)).name = "RestoreYes"
	var keep := button(v, I18n.t("Keep what I have"), func() -> void: open_menu("BackupRestore"), true)
	focus_later(keep)


## Android's Back: the open sheet goes back the way its own button does. False when none is open.
func back() -> bool:
	if host.sheet_layer.get_child_count() == 0:
		return false
	match open_name:
		"LanguageSheet":
			open_menu("LanguageButton")
		"RestartSheet":
			open_menu(confirm_return)
		"RestoreSheet":
			open_menu("BackupRestore")
		"PositionShelf":
			open_menu("SmallKnots")
		_:
			close_and_return()
	return true


func _open_link(address: String) -> void:
	open_url.call(address)


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.data["lang"] == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.data["lang"])


func open_languages() -> void:
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title, host.f_num, host.f_jp], true)
	var v := _sheet("LanguageSheet", host.menu_btn)
	heading(v, "Language", 26)
	var chosen := button(v, I18n.t("Device language"), func() -> void: _set_language(""), false, host.data["lang"] == "")
	for p in I18n.LANGS:
		var on: bool = host.data["lang"] == p[0]
		var b := button(v, p[1], func() -> void: _set_language(p[0]), false, on)
		b.name = "Lang_" + p[0]
		if on:
			chosen = b
	button(v, I18n.t("Close"), func() -> void: open_menu("LanguageButton"), true)
	focus_later(chosen)


func _set_language(code: String) -> void:
	host.data["lang"] = code
	host.persist()
	host.rebuild()
	host.sheets.open_menu("LanguageButton")


# ── result ──────────────────────────────────────────────────────────────────
## Shown once a game is over. A quiet "Ask for a head start" appears only after a loss to a
## computer that has no head start to give; it opens the menu at Head_1 and changes nothing.
func show_result() -> void:
	if not host.over():
		return
	var v := _sheet("ResultSheet", host.menu_btn)
	resting = true
	Look.label(v, Words.result_title(host), host.f_title, 32, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER).name = "ResultTitle"
	text(v, Words.reason(host), 18).name = "ReasonLine"
	if not host.data["two"]:
		Look.label(v, record_line(str(host.data["level"])), host.f_ui, 18, pal["soft"], HORIZONTAL_ALIGNMENT_CENTER).name = "RecordLine"
	var again := button(v, I18n.t("Play again"), func() -> void:
		close_sheets()
		host.at_rest()
		host.new_game(), true)
	again.name = "PlayAgain"
	if _asks_head():
		button(v, I18n.t("Ask for a head start"), func() -> void:
			close_sheets()
			open_menu("Head_1")).name = "AskHeadStart"
	button(v, I18n.t("See the board"), close_and_return)
	focus_later(again)
	if host.winner() == host.me or (host.data["two"] and host.winner() >= 0):
		host.celebrate()


## True when the player lost to a computer that plays without a head start of its own.
func _asks_head() -> bool:
	return not host.data["two"] and int(host.data["head"]) == 0 and str(host.data["level"]) in ASKS_HEAD and host.winner() == 1 - host.me
