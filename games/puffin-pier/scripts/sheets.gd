extends RefCounted
## The sheets: menu, languages and the confirmations. One at a time; opening a sheet moves focus into
## it and closing gives focus back. Help is in help_sheet.gd, the map of the pier in pier_sheet.gd.
## Shared parts (headings, switches, buttons) are here.

const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Tick = preload("res://scripts/tick.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const PierSheet = preload("res://scripts/pier_sheet.gd")
const Screen = preload("res://scripts/screen.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")

const PACE_TEXT := {"calm": "Calm", "middle": "Medium", "brisk": "Brisk"}
const HELP_TEXT := {"0": "None", "1": "A little", "2": "A lot"}
const LOOK_TEXT := {"auto": "Automatic", "day": "Day", "dusk": "Dusk"}
## The least height of the link to the policy: what the telemetry kit gives its own link.
const PRIVACY_HEIGHT := 48.0

var host = null
var pal: Dictionary = {}
var help_root: Control = null
var help_return: Control = null
var open_name := ""  # the node name of the open sheet, for Back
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
	open_name = ""
	host._fit_page()  # Larger text may have been switched in the menu
	host.render()


func close_and_return() -> void:
	var back := help_return
	help_return = null
	close_sheets()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus(not host.using_keys)
	host.render()


## A sheet is a panel over a dim layer; its controls go in the returned column.
func _sheet(node_name: String, back: Control) -> VBoxContainer:
	host.end_replay()
	host.view.let_go()
	host.run(0.0)
	close_sheets()
	help_return = back
	open_name = node_name
	var layer: Control = host.sheet_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	host.view.enabled = false  # a touch on the sheet is not a finger on the table under it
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
	panel.add_theme_stylebox_override("panel", Look.box(pal["ground"], 26, pal["rail_edge"], 3, Color(0, 0, 0, 0.35), 18, Vector2(0, 6), Vector4(18, 16, 18, 16)))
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


# ── parts (shared with help_sheet.gd and pier_sheet.gd) ─────────────────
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
		Screen.dress(host, b, true)
		b.add_theme_constant_override("h_separation", 8)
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


func open_pier() -> void:
	PierSheet.new(self).open()


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	var v := _sheet("MenuSheet", host.menu_btn)
	heading(v, "Menu", 24)
	var who := pairs(v)
	button(who, I18n.t("One player"), _choose_players.bind(false), false, not host.two()).name = "OnePlayer"
	button(who, I18n.t("Two players"), _choose_players.bind(true), false, host.two()).name = "TwoPlayers"
	button(v, I18n.t("Start this game again"), func() -> void:
		close_and_return()
		host.again()).name = "RestartButton"
	_game_choices(v)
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
	focus_later(target if target != null else v.find_child("TwoPlayers" if host.two() else "OnePlayer", true, false))


func _choose_players(for_two: bool) -> void:
	close_and_return()
	if for_two != host.two():
		host.open_table(host.data["table"], for_two)


## Puck speed, goals to win and the helping hand. Each counts at once, also in the game on the table.
func _game_choices(v: Control) -> void:
	heading(v, "Speed of the puck")
	_choice(v, "pace", ["calm", "middle", "brisk"], func(k) -> String: return I18n.t(PACE_TEXT[k]))
	heading(v, "Goals to win")
	_choice(v, "to_win", [3, 5, 7], func(k) -> String: return str(k))
	heading(v, "Helping hand, near side" if host.two() else "Helping hand for you")
	_choice(v, "help_near", [0, 1, 2], func(k) -> String: return I18n.t(HELP_TEXT[str(k)]))
	if host.two():
		heading(v, "Helping hand, far side")
		_choice(v, "help_far", [0, 1, 2], func(k) -> String: return I18n.t(HELP_TEXT[str(k)]))
	text(v, I18n.t("A smaller goal to guard and a bigger puffin."), 16)


func _choice(v: Control, field: String, values: Array, say: Callable) -> void:
	var row := flow(v)
	for k in values:
		var b := button(row, say.call(k), func() -> void:
			host.data[field] = k
			host.settings_changed()
			open_menu("%s_%s" % [field, k]), false, host.data[field] == k)
		b.name = "%s_%s" % [field, k]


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


## Shown only when the build can really send a local notification.
func _nudge_switch(v: Control) -> void:
	if not Nudges.available():
		return
	switch_row(v, "NudgeToggle", "Remind me about an unfinished game", host.nudges.scheduler.consented, func(on: bool) -> void:
		host.nudges.scheduler.set_consent(on))


func _set_look(look: String) -> void:
	host.data["look"] = look
	host.persist()
	host.rebuild()
	host.sheets.open_menu("Look_" + look)


func _backup(v: Control) -> void:
	heading(v, "Backup")
	var line := text(v, I18n.t("Copy your lamps, games and settings as text, or bring them back."), 16)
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


## Replacing saved lamps cannot be undone, so say what will happen first.
func confirm_restore(value: String) -> void:
	if Save.restore(value).is_empty():
		var line := host.sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Puffin Pier backup on the clipboard.")
		return
	var v := _sheet("RestoreSheet", host.menu_btn)
	heading(v, "Restore this backup?", 24)
	text(v, I18n.t("It replaces your lamps, unfinished games and settings."))
	button(v, I18n.t("Restore"), func() -> void:
		close_sheets()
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
		"RestoreSheet":
			open_menu("BackupRestore")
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
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title], true)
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
