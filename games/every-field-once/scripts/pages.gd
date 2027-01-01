extends RefCounted
## The sheets that cover the land. Three of them lie behind one another with a tab each: all field maps
## (parish_page.gd), how to play (guide_page.gd) and the settings, kept like a ledger; the play screen opens the
## first by the name of the map and the second by "?", and the tabs lead to the others, so there is no menu. The
## languages and the question before a restore are sheets of their own. One at a time; opening moves focus into it
## and closing gives focus back.

const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Nudges = preload("res://scripts/nudges.gd")
const GuidePage = preload("res://scripts/guide_page.gd")
const ParishPage = preload("res://scripts/parish_page.gd")
const LightView = preload("res://scripts/light_view.gd")
const Layout = preload("res://scripts/layout.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const I18n = preload("res://scripts/i18n.gd")

const LOOK_TEXT := {"auto": "Automatic", "day": "By day", "night": "By moonlight"}
const WIDEST := 560.0
## The least height of the link to the policy: what the telemetry kit gives its own link.
const PRIVACY_HEIGHT := 52.0
## The least height of every control of a page: 44 points on a phone 320 points wide.
const LEAST := 52.0
## [page, sign, spoken name] of each tab, in order.
const TABS := [["ParishPage", "fold", "All field maps"], ["HelpPage", "?", "How to play"], ["MenuPage", "book", "Settings"]]

static var _boxes := {}  # the tick boxes of each look

var host = null
var pal: Dictionary = {}
var help_root: Control = null
var came_from: Control = null
var _guide = null  # kept while its page is open: its signs call it
var open_name := ""  # the node name of the open page, for Back
## Opens a link (the privacy policy, support). Tests replace it to capture the address.
var open_url: Callable = _open_in_browser


func _init(h) -> void:
	host = h
	pal = h.pal


func is_open() -> bool:
	return host.page_layer.get_child_count() > 0


func close() -> void:
	var layer: Control = host.page_layer
	for c in layer.get_children():
		layer.remove_child(c)
		c.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.frame.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	help_root = null
	_guide = null
	open_name = ""
	host.render()


func close_and_return() -> void:
	var back_to := came_from
	came_from = null
	close()
	if back_to != null and is_instance_valid(back_to) and back_to.is_inside_tree():
		back_to.grab_focus(not host.using_keys)


## A page: its controls go in the returned column. Going from one sheet to the next keeps the button that opened
## the first one, for focus.
func page(node_name: String, title: String, from: Control, leave: Callable = Callable()) -> VBoxContainer:
	var first := not is_open() or came_from == null or not is_instance_valid(came_from)
	close()
	if first:
		came_from = from
	open_name = node_name
	var layer: Control = host.page_layer
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	host.frame.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # keyboard focus stays on the page
	var ground := ColorRect.new()
	ground.color = pal["ground"]
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ground)
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(safe)
	SafeArea.attach(safe)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	safe.add_child(all)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	all.add_child(top)
	var title_in: Control = top
	if TABS.any(func(t: Array) -> bool: return t[0] == node_name):
		for t in TABS:
			top.add_child(_tab(t, t[0] == node_name))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		title_in = all
	var line := ColorRect.new()
	line.color = pal["ink"]
	line.custom_minimum_size.y = 2
	if title_in == all:
		all.add_child(line)
	var name_label := Look.label(title_in, I18n.t(title), host.f_title, 26, pal["ink"])
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if title_in == top:
		all.add_child(line)
	var x: Button = Layout.icon(host, "shut", "Close", 52)
	x.name = "CloseButton"
	x.pressed.connect(func() -> void:
		host.motion.press(x)
		if leave.is_valid():
			leave.call()
		else:
			close_and_return())
	top.add_child(x)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(sc)
	var v := VBoxContainer.new()
	v.name = node_name
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inset := MarginContainer.new()  # keeps the scroll bar off the buttons
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if host.is_layout_rtl() else "margin_right", 12)
	inset.add_theme_constant_override("margin_bottom", 16)
	inset.add_child(v)
	sc.add_child(inset)
	# Not wider than is comfortable to read.
	var fit := func() -> void:
		if not is_instance_valid(safe) or not safe.is_inside_tree():
			return
		var side := maxf(14.0, (layer.size.x - WIDEST) / 2.0)
		safe.add_theme_constant_override("margin_left", int(side))
		safe.add_theme_constant_override("margin_right", int(side))
		safe.add_theme_constant_override("margin_top", 8)
	layer.resized.connect(fit)
	safe.tree_exiting.connect(func() -> void:
		if layer.resized.is_connected(fit):
			layer.resized.disconnect(fit))
	fit.call()
	if not host.motion.reduced_motion and not host.instant:
		safe.modulate.a = 0.0
		host.create_tween().tween_property(safe, "modulate:a", 1.0, 0.14)
	return v


## The tab of a sheet: it stands on the line of the page; the open one is filled.
func _tab(t: Array, is_open_one: bool) -> Button:
	var b: Button = Layout.button(host, "?", "", 64) if t[1] == "?" else Layout.icon(host, t[1], t[2], 64)
	b.name = "Tab_" + t[0]
	b.accessibility_name = I18n.t("%s, selected") % I18n.t(t[2]) if is_open_one else I18n.t(t[2])
	Layout.dress(host, b, is_open_one, 24)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var shape := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		shape.corner_radius_bottom_left = 0
		shape.corner_radius_bottom_right = 0
		shape.border_width_bottom = 0
		b.add_theme_stylebox_override(st, shape)
	if t[1] != "?" and is_open_one:
		b.ink = pal["on_main"]
	var go: Callable = {"ParishPage": open_parish, "HelpPage": open_help, "MenuPage": open_menu}[t[0]]
	b.pressed.connect(func() -> void:
		if not is_open_one:
			Feedback.play("page", host)
			go.call())
	return b


# ── parts (shared with guide_page.gd and parish_page.gd) ────────────────────
## Headings are translated here; text() takes a string that is already translated.
func heading(v: Control, value: String, px: int = 20) -> Label:
	return Look.label(v, I18n.t(value), host.f_title, px, pal["ink"])


func text(v: Control, value: String, px: int = 18) -> Label:
	return Look.label(v, value, host.f_ui, px, pal["ink"] if px >= 18 else pal["soft"])


func button(parent: Node, label: String, action: Callable, primary: bool = false, chosen: bool = false) -> Button:
	var b: Button = Layout.button(host, label, label, 56)
	if chosen:
		b.accessibility_name = I18n.t("%s, selected") % label
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Side by side, whole words decide the width and the row wraps; alone, the text wraps.
	if not parent is HFlowContainer and not parent is HBoxContainer:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary or chosen:
		Layout.dress(host, b, true)
	if chosen:  # a tick as well: the chosen one is not told by its colour alone
		b.set_meta("ticked", true)
		b.draw.connect(func() -> void:
			var at := Vector2(20.0, b.size.y * 0.5)
			b.draw_polyline(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(-2, 6), at + Vector2(8, -7)]), b.get_theme_color("font_color"), 3.0, true))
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


func switch_row(v: Control, node_name: String, label: String, is_on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = label
	b.accessibility_name = I18n.t(label)
	b.button_pressed = is_on
	b.add_theme_font_override("font", host.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, pal["ink"])
	# a line of the ledger: ruled under, with a box to tick at its end
	var clear := Look.box(Color(0, 0, 0, 0), 0, pal["guide"], 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 4, 4, 4))
	clear.border_width_bottom = 2
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, clear)
	b.add_theme_stylebox_override("focus", Look.focus_ring(pal["ink"], 8))
	b.custom_minimum_size.y = LEAST
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for k in ["checked", "checked_mirrored"]:
		b.add_theme_icon_override(k, _tick_box(true))
	for k in ["unchecked", "unchecked_mirrored"]:
		b.add_theme_icon_override(k, _tick_box(false))
	b.toggled.connect(action)
	v.add_child(b)
	return b


## The box at the end of a ledger line: empty, or filled with a tick.
func _tick_box(ticked: bool) -> Texture2D:
	var hex := func(key: String) -> String: return "#" + (pal[key] as Color).to_html(false)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="34" height="34"><rect x="2.5" y="2.5" width="29" height="29" fill="%s" stroke="%s" stroke-width="3"/>%s</svg>' % [
		hex.call("main" if ticked else "panel"), hex.call("ink"),
		'<path d="M9 17.5 L15 24 L26 10" fill="none" stroke="%s" stroke-width="4.5"/>' % hex.call("on_main") if ticked else ""]
	var key := "%s%s" % [svg, ticked]
	if not _boxes.has(key):
		var img := Image.new()
		img.load_svg_from_string(svg, 2.0)
		var tex := ImageTexture.create_from_image(img)
		tex.set_size_override(Vector2i(34, 34))
		_boxes[key] = tex
	return _boxes[key]


## Focus a page's control once the page has its size. A page to read (`top`) stays at its first line.
func focus_later(b: Control, top: bool = false) -> void:
	for _i in 2:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		await host.get_tree().process_frame
	if not is_instance_valid(b) or not b.is_inside_tree() or not is_instance_valid(host) or not host.is_inside_tree():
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
	var guide := GuidePage.new(self)
	guide.open()  # closes the page before it, which forgets that page's guide
	_guide = guide


func open_parish() -> void:
	ParishPage.new(self).open()


# ── settings ────────────────────────────────────────────────────────────────
func open_menu(refocus: String = "") -> void:
	var v := page("MenuPage", "Settings", host.help_btn)
	switch_row(v, "ReduceMotionToggle", "Reduce motion", host.motion.reduced_motion, func(is_on: bool) -> void:
		host.motion.reduced_motion = is_on
		host.persist())
	Feedback.attach_toggles(host)
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle"]:
		var tb := v.find_child(n, true, false) as BaseButton
		if tb != null:
			tb.accessibility_name = I18n.t(tb.text)
			tb.accessibility_description = I18n.t(tb.accessibility_description)
	if Nudges.available():  # only when the build can really send a local notification
		switch_row(v, "NudgeToggle", "Remind me about a road left unfinished", host.nudges.scheduler.consented, func(is_on: bool) -> void:
			host.nudges.scheduler.set_consent(is_on))
	heading(v, "Light")
	var looks := VBoxContainer.new()
	looks.add_theme_constant_override("separation", 8)
	v.add_child(looks)
	for look in Palette.LOOKS:
		_view(looks, look)
	heading(v, "Language")
	button(v, _language_label(), open_languages).name = "LanguageButton"
	heading(v, "Backup")
	var line := text(v, I18n.t("Copy your roads and settings as text, or bring them back."), 16)
	line.name = "BackupLine"
	var row := flow(v)
	button(row, I18n.t("Copy"), func() -> void:
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			return
		DisplayServer.clipboard_set(Save.backup(host.data))
		line.text = I18n.t("Copied. Paste it somewhere safe.")).name = "BackupCopy"
	button(row, I18n.t("Restore"), func() -> void: confirm_restore(_clipboard())).name = "BackupRestore"
	# Said only by builds that can send anonymous statistics; the switch appears in the same builds.
	var stats: Node = host.get_node_or_null("/root/FoundryTelemetry")
	if stats != null and stats.available():
		text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16)
	heading(v, "About")
	text(v, I18n.t("180 field maps in six parishes. Each has exactly one road, and it can be reasoned out."), 16).name = "AboutLine"
	text(v, I18n.t("Version %s") % str(ProjectSettings.get_setting("application/config/version")), 16).name = "VersionLine"
	var policy := button(v, I18n.t("Privacy policy"), _open_link.bind(Palette.PRIVACY_URL))
	policy.name = "PrivacyButton"
	policy.custom_minimum_size.y = PRIVACY_HEIGHT
	button(v, I18n.t("Support"), _open_link.bind(Palette.SUPPORT_URL)).name = "SupportButton"
	var target := v.find_child(refocus, true, false) if refocus != "" else null
	focus_later(target if target != null else host.page_layer.find_child("CloseButton", true, false), refocus == "")


## The words of a choice of light stand after its picture, on the left or, in Arabic and Hebrew, on the right.
func _beside_picture() -> Vector4:
	var far := LightView.WIDE + 20.0
	return Vector4(8, 4, far, 4) if host.is_layout_rtl() else Vector4(far, 4, 8, 4)


## A choice of light, shown as the same bit of land in that light; the chosen one has a tick.
func _view(parent: Control, look: String) -> void:
	var b := LightView.new()
	b.look = look
	b.chosen = host.data["look"] == look
	b.pal = pal
	b.name = "Look_" + look
	b.text = I18n.t(LOOK_TEXT[look])
	b.accessibility_name = I18n.t("%s, selected") % b.text if b.chosen else b.text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(60, LightView.HIGH)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta("ticked", b.chosen)
	b.add_theme_font_override("font", host.f_ui_bold)
	Layout.font_px(b, 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, pal["ink"])
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Look.box(pal["panel"], 0, pal["ink"], 4 if b.chosen else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, _beside_picture()))
	b.add_theme_stylebox_override("focus", Look.focus_ring(pal["ink"], 0))
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		_set_look(look))
	parent.add_child(b)


func _set_look(look: String) -> void:
	host.data["look"] = look
	host.persist()
	host.rebuild()
	host.pages.open_menu("Look_" + look)


func _clipboard() -> String:
	return DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""


## Replacing a saved game cannot be undone, so say what will happen first.
func confirm_restore(value: String) -> void:
	if Save.restore(value).is_empty():
		var line := host.page_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Every Field Once backup on the clipboard.")
		return
	var back_to_menu := func() -> void: open_menu("BackupRestore")
	var v := page("RestorePage", "Restore this backup?", host.help_btn, back_to_menu)
	text(v, I18n.t("It replaces your roads and your settings."))
	button(v, I18n.t("Restore"), func() -> void:
		close()
		host.adopt_backup(value)).name = "RestoreYes"
	var keep := button(v, I18n.t("Keep playing"), back_to_menu, true)
	focus_later(keep)


## Android's Back: the open page goes back the way its own close button does. False when none is open.
func back() -> bool:
	if not is_open():
		return false
	match open_name:
		"LanguagePage":
			open_menu("LanguageButton")
		"RestorePage":
			open_menu("BackupRestore")
		_:
			close_and_return()
	return true


func _open_link(address: String) -> void:
	open_url.call(address)


## Never from a test run: the UI sweep presses every button, and each press would open a real browser tab.
static func _open_in_browser(address: String) -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(address)


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if host.data["lang"] == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(host.data["lang"])


func open_languages() -> void:
	I18n.attach_fallbacks([host.f_ui, host.f_ui_bold, host.f_title], true)
	var v := page("LanguagePage", "Language", host.help_btn, func() -> void: open_menu("LanguageButton"))
	var chosen := button(v, I18n.t("Device language"), func() -> void: _set_language(""), false, host.data["lang"] == "")
	for p in I18n.LANGS:
		var is_on: bool = host.data["lang"] == p[0]
		var b := button(v, p[1], func() -> void: _set_language(p[0]), false, is_on)
		b.name = "Lang_" + p[0]
		if is_on:
			chosen = b
	focus_later(chosen)


func _set_language(code: String) -> void:
	host.data["lang"] = code
	host.persist()
	host.rebuild()
	host.pages.open_menu("LanguageButton")
