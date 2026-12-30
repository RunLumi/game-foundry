extends RefCounted
## The sheets over the page: menu with settings, map of the boards, your eye, languages, help.
## Reads and changes the game through `g` (main.gd); owns only its own nodes.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Strip = preload("res://scripts/strip.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Model = preload("res://scripts/game_state.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const EyeLog = preload("res://scripts/eye_log.gd")
const EyeView = preload("res://scripts/eye_view.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

const SUPPORT_URL := "https://runlumi.app/games/good-eye/"
const PER_ROW := 5
const SHARE := 0.76


## One board in the map: its number and its paper mark.
class MapCell extends Button:
	var mark := "locked"
	var paper: Dictionary = P.PAPERS[0]

	func _draw() -> void:
		Strip.paint_mark(self, mark, Vector2(size.x * 0.5, size.y - 17.0), 8.0, paper)


var g: Control
var sheet_layer: Control
var page := ""  # "menu", "map", "eye", "language", "help", or "" when none is open
var _return_focus: Control = null
var _scroll: ScrollContainer = null


func _init(owner: Control) -> void:
	g = owner


# ── frame ───────────────────────────────────────────────────────────────────
func is_open() -> bool:
	return page != ""


func close_all() -> void:
	for child in sheet_layer.get_children():
		sheet_layer.remove_child(child)
		child.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if page == "language":
		g.font_fallbacks()  # the list had borrowed fonts for every script
	page = ""
	_scroll = null
	g.page_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var back_to := _return_focus
	_return_focus = null
	if back_to != null and is_instance_valid(back_to) and back_to.is_visible_in_tree():
		back_to.grab_focus(true)


## Back key: pages opened from the menu return to it, the others close.
func back() -> void:
	if page in ["language", "eye"]:
		open_menu()
	else:
		close_all()


## Opens an empty sheet with a title and returns [body, foot].
func _sheet(name: String, title: String, return_focus: Control) -> Array:
	_return_focus = null
	close_all()
	page = name
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	g.page_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # Tab stays in the sheet
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = P.SHADE
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_all())
	sheet_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view: Vector2 = g.get_viewport_rect().size
	var width := minf(view.x - 16.0, 580.0)
	var panel := PanelContainer.new()
	var paper := Keys.box(P.PAGE, P.INK, 2, 22)
	paper.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", paper)
	sheet_layer.add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5
	panel.offset_top = -8.0
	panel.offset_bottom = -8.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	panel.add_child(foot)
	Keys.label(foot, title, title_font(title), 26)
	_scroll = ScrollContainer.new()
	_scroll.name = "SheetScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, clampf(view.y * SHARE - 130.0, 120.0, 720.0))
	foot.add_child(_scroll)
	var clear_of_bar := MarginContainer.new()
	clear_of_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_of_bar.add_theme_constant_override("margin_left" if g.is_layout_rtl() else "margin_right", 14)
	_scroll.add_child(clear_of_bar)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	clear_of_bar.add_child(body)
	if not g.motion.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.16)
	return [body, foot]


## A title is set in one typeface: the display face only when it has every letter.
func title_font(text: String) -> Font:
	return g.f_display if I18n.title_covers(g.f_display, text) else g.f_ui_bold


func _close_key(foot: Control, text: String, pressed: Callable) -> void:
	var key := Keys.wide(text, pressed)
	key.name = "CloseKey"
	foot.add_child(key)
	key.grab_focus(true)


func _heading(v: Control, text: String) -> void:
	Keys.label(v, text, g.f_ui_bold, 17, P.MUTED)


func _text(v: Control, text: String, bold: bool = false) -> Label:
	return Keys.label(v, text, g.f_ui_bold if bold else g.f_ui, 17)


func _key(v: Control, node_name: String, text: String, pressed: Callable, kind: String = "plain", chosen: bool = false) -> Button:
	var key := Keys.wide(text, pressed, kind, chosen)
	key.name = node_name
	v.add_child(key)
	return key


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	var parts := _sheet("menu", I18n.t("Menu"), g.menu_button)
	var v: VBoxContainer = parts[0]
	if not Model.is_levels(g.state):
		_key(v, "BoardsKey", I18n.t("Back to the boards"), _go.bind("levels"), "primary")
	_key(v, "MapKey", I18n.t("Map of the boards"), func() -> void: open_map(g.menu_button))
	if g.state["mode"] != "daily":
		_key(v, "DailyKey", I18n.t("Daily five"), _go.bind("daily"))
		_text(v, Daily.status_text(g._today_utc()))
	if g.state["mode"] != "practice":
		_key(v, "PracticeKey", I18n.t("Practice"), _go.bind("practice"))
		_text(v, I18n.t("New shapes without end, and the page says which piece is larger."))
	_key(v, "EyeKey", I18n.t("Your eye"), open_eye)
	_heading(v, I18n.t("Settings"))
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", g.motion.reduced_motion, g.set_reduced_motion))
	Feedback.attach_toggles(g)
	_localize_switches(v)
	_key(v, "LanguageKey", I18n.t("Language: %s") % _language_name(g.lang), open_language)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."))
	_key(v, "SupportKey", I18n.t("Support"), func() -> void: open_url(SUPPORT_URL))
	_close_key(parts[1], I18n.t("Close"), close_all)


func open_url(url: String) -> void:
	if DisplayServer.get_name() != "headless":  # tests never leave the game
		OS.shell_open(url)


func _go(mode: String) -> void:
	close_all()
	g._switch_mode(mode)


## The key text stays English for the shared switch code; Godot translates it on screen.
func _switch(node_name: String, text: String, on: bool, toggled: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = I18n.t(text)
	b.set_pressed_no_signal(on)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 18)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(item, P.INK)
	for item in ["checked", "unchecked"]:
		b.add_theme_icon_override(item, _switch_icon(item == "checked"))
		b.add_theme_icon_override(item + "_mirrored", _switch_icon(item == "checked", true))
	for item in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Keys.box(P.CLEAR, P.INK, 3))
	b.toggled.connect(toggled)
	return b


## On: a cobalt track with the knob at the far end; off: an outlined track, so the two differ
## without colour.
static func _switch_icon(on: bool, mirrored: bool = false) -> ImageTexture:
	const W := 104
	const H := 60
	var image := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var knob_x := W - 30.0 if on != mirrored else 30.0
	for y in H:
		for x in W:
			var p := Vector2(x + 0.5, y + 0.5)
			var axis := Vector2(clampf(p.x, 30.0, W - 30.0), H * 0.5)
			var edge := 28.0 - p.distance_to(axis)
			var knob := 18.0 - p.distance_to(Vector2(knob_x, H * 0.5))
			var color := P.COBALT if on else (P.INK if edge < 5.0 else P.PAGE)
			if knob > 0.0:
				color = color.lerp(P.WHITE if on else P.INK, clampf(knob, 0.0, 1.0))
			color.a = clampf(edge, 0.0, 1.0)
			image.set_pixel(x, y, color)
	image.resize(52, 30, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


## The shared switches bring English text for screen readers: say it in the game's language.
## The statistics switch joins them a moment later, and only in store builds.
func _localize_switches(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for node in v.find_children(pattern, "BaseButton", true, false):
			_say_translated(node)
	if not v.child_entered_tree.is_connected(_on_switch_added):
		v.child_entered_tree.connect(_on_switch_added)


func _on_switch_added(node: Node) -> void:
	if node is BaseButton and node.name == &"TelemetryShareToggle":
		_say_translated(node)


func _say_translated(node: Node) -> void:
	var b := node as Button
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── map ─────────────────────────────────────────────────────────────────────
func open_map(return_focus: Control = null) -> void:
	var parts := _sheet("map", I18n.t("Map of the boards"), return_focus)
	var v: VBoxContainer = parts[0]
	var marks: Array = Model.journey_marks(g.state)
	_text(v, I18n.t("Boards done: %d of %d") % [Model.passed_count(g.state), Model.COUNT], true)
	for line in [Milestones.badges_text(Model.COUNT), Milestones.next_text(Model.COUNT)]:
		if not str(line).is_empty():
			_text(v, str(line))
	var here: Control = null
	var current: int = g.state["level_index"]
	for chapter in ceili(float(Model.COUNT) / Chapters.SIZE):
		var first := chapter * Chapters.SIZE
		_heading(v, "%s · %d–%d" % [Chapters.name_of(first + 1), first + 1, mini(first + Chapters.SIZE, Model.COUNT)])
		var grid := GridContainer.new()
		grid.columns = PER_ROW
		grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		v.add_child(grid)
		for index in range(first, mini(first + Chapters.SIZE, Model.COUNT)):
			var cell := _map_cell(index, marks[index], P.paper_of(chapter))
			grid.add_child(cell)
			if index == current:
				here = cell
	_close_key(parts[1], I18n.t("Close"), close_all)
	_show_place.call_deferred(here)


func _map_cell(index: int, mark: String, paper: Dictionary) -> MapCell:
	var cell := MapCell.new()
	cell.name = "Board%d" % (index + 1)
	var here: bool = index == int(g.state["level_index"])
	cell.mark = "current_passed" if here and mark == "passed" else ("current" if here else mark)
	cell.paper = paper
	cell.text = str(index + 1)
	cell.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	cell.custom_minimum_size = Vector2(44, 62)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.disabled = mark == "locked"
	Keys._dress(cell, P.PAGE_ALT, P.INK, P.INK if here else P.LINE, 3 if here else 1, 0)
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = cell.get_theme_stylebox(item).duplicate()
		box.content_margin_left = 2.0
		box.content_margin_right = 2.0
		box.content_margin_top = 4.0
		box.content_margin_bottom = 32.0
		cell.add_theme_stylebox_override(item, box)
	cell.add_theme_font_size_override("font_size", 17)
	cell.add_theme_color_override("font_disabled_color", P.MUTED)
	var spoken := {"passed": "Board %d, done", "current": "Board %d, open", "open": "Board %d, open", "locked": "Board %d, closed"}
	cell.accessibility_name = I18n.t(spoken[mark]) % (index + 1)
	cell.pressed.connect(func() -> void:
		close_all()
		g.open_level(index))
	return cell


func _show_place(cell: Control) -> void:
	if page != "map" or not is_instance_valid(_scroll) or not is_instance_valid(cell):
		return
	await g.get_tree().process_frame
	if page == "map" and is_instance_valid(_scroll) and is_instance_valid(cell):
		_scroll.scroll_vertical = int(cell.global_position.y - _scroll.global_position.y + _scroll.scroll_vertical - _scroll.size.y * 0.4)


# ── your eye ────────────────────────────────────────────────────────────────
func open_eye() -> void:
	var parts := _sheet("eye", I18n.t("Your eye"), g.menu_button)
	var v: VBoxContainer = parts[0]
	var cuts := EyeLog.read()
	_text(v, I18n.t("Counts the first cut of every shape, when no hint was used."))
	if cuts.is_empty():
		_text(v, I18n.t("Nothing here yet."), true)
	else:
		_text(v, I18n.t("Latest %d cuts: %s points off half on average. Closest: %s.") % [
			EyeLog.recent(cuts).size(), "%.1f" % EyeLog.average_error(EyeLog.recent(cuts)), "%.1f" % EyeLog.best_error(cuts)], true)
		var progress := EyeLog.progress(cuts)
		if not progress.is_empty():
			_text(v, I18n.t("First 20 cuts: %s. Latest 20: %s.") % ["%.1f" % progress[0], "%.1f" % progress[1]])
		_lean_block(v, cuts, "flat")
		_lean_block(v, cuts, "steep")
	_text(v, I18n.t("Kept on this device only."))
	_close_key(parts[1], I18n.t("Back"), open_menu)


func _lean_block(v: Control, cuts: Array, axis: String) -> void:
	var mine := cuts.filter(func(cut: Dictionary) -> bool: return cut["a"] == axis)
	var view := EyeView.new()
	view.name = "Eye_%s" % axis
	view.custom_minimum_size = Vector2(0, 150)
	view.setup(EyeLog.recent(mine), axis, P.PAPERS[0 if axis == "flat" else 1])
	v.add_child(view)
	var line := _text(v, lean_line(cuts, axis, mine.size()), true)
	view.accessibility_name = line.text


## What can honestly be said about one kind of cut.
static func lean_line(cuts: Array, axis: String, count: int) -> String:
	if count < EyeLog.MIN_FOR_LEAN:
		var few := "Flat cuts so far: %d. From %d on, this page says how your eye leans." if axis == "flat" \
			else "Steep cuts so far: %d. From %d on, this page says how your eye leans."
		return I18n.t(few) % [count, EyeLog.MIN_FOR_LEAN]
	var lean := EyeLog.lean(cuts, axis)
	if is_zero_approx(lean):
		return I18n.t("Flat cuts: your eye leans to neither side.") if axis == "flat" \
			else I18n.t("Steep cuts: your eye leans to neither side.")
	var side := ("lower" if lean > 0.0 else "upper") if axis == "flat" else ("right" if lean > 0.0 else "left")
	return I18n.t(Words.LEANS[side]) % ("%.1f" % absf(lean))


# ── language ────────────────────────────────────────────────────────────────
func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


## The device's language first, then each shipped language in its own name.
func open_language() -> void:
	g.font_fallbacks(true)
	var parts := _sheet("language", I18n.t("Language"), g.menu_button)
	for code in [""] + I18n.offered().map(func(pair: Array) -> String: return pair[0]):
		var key := _key(parts[0], "Lang_%s" % code, _language_name(code), _pick_language.bind(code), "plain", g.lang == code)
		key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_close_key(parts[1], I18n.t("Back"), open_menu)


func _pick_language(code: String) -> void:
	g.set_language(code)
	g.relocalize()
	g.sheets.open_menu()


# ── help ────────────────────────────────────────────────────────────────────
func open_help(return_focus: Control = null) -> void:
	var parts := _sheet("help", I18n.t("How to play"), return_focus)
	HelpSheet.fill(parts[0], g)
	_close_key(parts[1], I18n.t("Close"), close_all)
