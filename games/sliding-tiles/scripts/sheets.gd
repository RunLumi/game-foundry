extends RefCounted
## The sheets over the page: boards, one book, the finished board, menu with settings and backup,
## languages, help. Reads and changes the game through `g` (main.gd); owns only its own nodes.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Signs = preload("res://scripts/signs.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/display.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Trays = preload("res://scripts/trays.gd")
const Save = preload("res://scripts/save.gd")
const Daily = preload("res://scripts/daily.gd")
const Words = preload("res://scripts/words.gd")
const Pictures = preload("res://scripts/pictures.gd")
const BoardView = preload("res://scripts/board_view.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

const SUPPORT_URL := "https://runlumi.app/games/sliding-tiles/"
const PER_ROW := 5
const SHARE := 0.78


## One board of a book: its number, and below it how far it is.
class BoardCell extends Button:
	var mark := "open"

	func _draw() -> void:
		Signs.draw(self, mark, Vector2(size.x * 0.5, size.y - 18.0), 11.0, P.ACCENT if mark == "done" else P.MUTED)


## How much of a book is done.
class Bar extends Control:
	var share := 0.0

	func _draw() -> void:
		var track := Keys.box(P.CLEAR, P.EDGE, 1, 5)
		draw_style_box(track, Rect2(Vector2.ZERO, size))
		if share > 0.0:
			var width := maxf(size.y, size.x * share)
			draw_style_box(Keys.box(P.ACCENT, P.CLEAR, 0, 5), Rect2(size.x - width if is_layout_rtl() else 0.0, 0, width, size.y))


var g: Control
var sheet_layer: Control
var page := ""  # "menu", "books", "book", "plan", "confirm", "language", "help", or "" when none is open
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
	g.board.queue_redraw()  # High contrast may have been switched
	g.fit_board.call_deferred()  # Larger text may have changed the room for the board
	var back_to := _return_focus
	_return_focus = null
	if back_to != null and is_instance_valid(back_to) and back_to.is_visible_in_tree():
		back_to.grab_focus(true)


## Back key: pages opened from the menu return to it, the others close.
func back() -> void:
	if page in ["language", "confirm"]:
		open_menu()
	elif page == "book":
		open_books(_return_focus)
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
	var paper := Keys.box(P.SHEET, P.EDGE, 2, 18)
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
	Keys.label(foot, title, title_font(title), _title_px(title, width - 42.0))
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


## The largest size, 26 at most, at which the title keeps one line.
func _title_px(text: String, room: float) -> int:
	var scale := Display.LARGE_SCALE if Display.large_text else 1.0
	var px := 26
	while px > 15 and title_font(text).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, ceili(px * scale)).x > room:
		px -= 1
	return px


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
	if g.in_daily():
		_key(v, "BoardsKey", I18n.t("Back to the boards"), func() -> void:
			close_all()
			g.close_daily(), "primary")
	var again := _key(v, "RestartKey", I18n.t("Start again"), func() -> void:
		if int(g.part["moves"]) > 20 and not g.is_solved():
			confirm_restart()
		else:
			close_all()
			g.restart())
	again.disabled = not g.can_restart()
	_heading(v, I18n.t("Settings"))
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", g.motion.reduced_motion, g.set_reduced_motion))
	Feedback.attach_toggles(g)
	_localize_switches(v)
	_key(v, "LanguageKey", I18n.t("Language: %s") % _language_name(g.state["lang"]), open_language)
	_backup(v)
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."))
	_key(v, "SupportKey", I18n.t("Support"), func() -> void: open_url(SUPPORT_URL))
	_close_key(parts[1], I18n.t("Close"), close_all)


## Many slides cannot be brought back, so ask first.
func confirm_restart() -> void:
	var parts := _sheet("confirm", I18n.t("Start again"), g.menu_button)
	_text(parts[0], I18n.t("The tiles go back to where they began. This cannot be undone."))
	_key(parts[0], "RestartYes", I18n.t("Start again"), func() -> void:
		close_all()
		g.restart())
	_close_key(parts[1], I18n.t("Keep playing"), open_menu)


func _backup(v: VBoxContainer) -> void:
	_heading(v, I18n.t("Backup"))
	var line := _text(v, I18n.t("Copy your boards and settings as text, or bring them back."))
	line.name = "BackupLine"
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	v.add_child(row)
	_key(row, "BackupCopy", I18n.t("Copy"), func() -> void:
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(Save.backup(g.state))
			line.text = I18n.t("Copied. Paste it somewhere safe."))
	_key(row, "BackupRestore", I18n.t("Restore"), func() -> void:
		confirm_restore(DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""))


## Replacing a saved game cannot be undone, so say what will happen first.
func confirm_restore(value: String) -> void:
	if Save.restore(value).is_empty():
		var line := sheet_layer.find_child("BackupLine", true, false) as Label
		if line != null:
			line.text = I18n.t("No Sliding Tiles backup on the clipboard.")
		return
	var parts := _sheet("confirm", I18n.t("Restore this backup?"), g.menu_button)
	_text(parts[0], I18n.t("It replaces your boards and your settings."))
	_key(parts[0], "RestoreYes", I18n.t("Restore"), func() -> void:
		close_all()
		g.adopt_backup(value))
	_close_key(parts[1], I18n.t("Keep what I have"), open_menu)


func open_url(url: String) -> void:
	if DisplayServer.get_name() != "headless":  # tests never leave the game
		OS.shell_open(url)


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
	b.mouse_filter = Control.MOUSE_FILTER_PASS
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


## On: an filled track with the knob at the far end; off: an outlined track, so the two differ
## without color.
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
			var color := P.ACCENT if on else (P.INK if edge < 5.0 else P.SHEET)
			if knob > 0.0:
				color = color.lerp(P.ON_ACCENT if on else P.INK, clampf(knob, 0.0, 1.0))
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
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── boards ──────────────────────────────────────────────────────────────────
## Today's board and the five books. All of them are open from the first minute.
func open_books(return_focus: Control = null) -> void:
	var parts := _sheet("books", I18n.t("Boards"), return_focus)
	var v: VBoxContainer = parts[0]
	var today := Trays.day(Daily.today())
	_key(v, "DailyKey", "%s · %s" % [I18n.t("Today's board"), Words.size_name(today["n"])], func() -> void:
		close_all()
		g.open_daily(), "primary")
	_text(v, Daily.status_text(Daily.today()))
	for book in Trays.NAMES.size():
		var done := Save.done_in(g.state, book)
		var here: bool = not g.in_daily() and Trays.book_of(g.index()) == book
		var name := Words.book_name(book)
		var key := _key(v, "Book%d" % book, "%s · %s" % [name, Words.size_name(Trays.SIDES[book])], open_book.bind(book, return_focus), "plain", here)
		key.accessibility_name = "%s, %s. %s" % [name, Words.size_name(Trays.SIDES[book]), I18n.t("Boards done: %d of %d") % [done, Trays.LENGTH[book]]]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var bar := Bar.new()
		bar.share = float(done) / Trays.LENGTH[book]
		bar.custom_minimum_size.y = 10
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var number := _text(row, "%d / %d" % [done, Trays.LENGTH[book]])
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.size_flags_horizontal = Control.SIZE_SHRINK_END
	for line in Words.badges(g.state):
		if not str(line).is_empty():
			_text(v, str(line))
	_close_key(parts[1], I18n.t("Close"), close_all)


func mark_of(index: int) -> String:
	if g.state["done"].has(str(index)):
		return "done"
	return "begun" if g.state["boards"].has(str(index)) else "open"


func open_book(book: int, return_focus: Control = null) -> void:
	var parts := _sheet("book", "%s · %s" % [Words.book_name(book), Words.size_name(Trays.SIDES[book])], return_focus)
	var v: VBoxContainer = parts[0]
	_text(v, I18n.t("Boards done: %d of %d") % [Save.done_in(g.state, book), Trays.LENGTH[book]])
	var here: Control = null
	for ten in Trays.LENGTH[book] / Trays.PER_PAGE:
		var first: int = Trays.FIRST[book] + ten * Trays.PER_PAGE
		var grid := GridContainer.new()
		grid.columns = PER_ROW
		grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		v.add_child(grid)
		for i in range(first, first + Trays.PER_PAGE):
			var is_here: bool = not g.in_daily() and i == g.index()
			var cell := _board_cell(i, mark_of(i), is_here)
			grid.add_child(cell)
			if is_here:
				here = cell
	_close_key(parts[1], I18n.t("Back"), open_books.bind(return_focus))
	_show_place.call_deferred(here)


func _board_cell(index: int, mark: String, here: bool) -> BoardCell:
	var cell := BoardCell.new()
	cell.name = "Board%d" % (index + 1)
	cell.mark = mark
	cell.text = str(Trays.number_of(index))
	cell.custom_minimum_size = Vector2(44, 62)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Keys.dress(cell, P.SHEET, P.INK, P.ACCENT if here else P.EDGE, 3 if here else 1)
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = cell.get_theme_stylebox(item).duplicate()
		box.content_margin_left = 2.0
		box.content_margin_right = 2.0
		box.content_margin_top = 4.0
		box.content_margin_bottom = 30.0
		cell.add_theme_stylebox_override(item, box)
	cell.add_theme_font_size_override("font_size", 17)
	var spoken := {"done": "Board %d, done", "begun": "Board %d, begun", "open": "Board %d, open"}
	cell.accessibility_name = I18n.t(spoken[mark]) % Trays.number_of(index)
	cell.pressed.connect(func() -> void:
		close_all()
		if g.in_daily() or index != g.index() or g.is_solved():
			g.open_board(index))
	return cell


func _show_place(cell: Control) -> void:
	if page != "book" or not is_instance_valid(_scroll) or not is_instance_valid(cell):
		return
	await g.get_tree().process_frame
	if page == "book" and is_instance_valid(_scroll) and is_instance_valid(cell):
		_scroll.scroll_vertical = int(cell.global_position.y - _scroll.global_position.y + _scroll.scroll_vertical - _scroll.size.y * 0.4)


# ── the finished board ──────────────────────────────────────────────────────
## The board as it will be, large, with every number.
func open_plan(return_focus: Control = null) -> void:
	var parts := _sheet("plan", I18n.t("The finished board"), return_focus)
	var v: VBoxContainer = parts[0]
	var art := BoardView.new()
	art.name = "PlanBoard"
	art.small = true
	art.still = true
	art.font = g.board.font
	art.face = "numbers" if g.state["face"] == "numbers" else "both"
	art.plank = g.board.plank
	art.picture = g.board.picture
	art.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var side: float = minf(g.get_viewport_rect().size.x - 80.0, 420.0)
	art.custom_minimum_size = Vector2(side, side)
	v.add_child(art)
	art.open(g.tray["n"], g.tray["goal"], g.tray["goal"])
	art.solved = false
	art._fill = 0.0
	art.accessibility_name = I18n.t("The finished board")
	if art.face != "numbers":
		_text(v, I18n.t(Pictures.NAMES[g.tray["picture"]])).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_key(parts[1], I18n.t("Close"), close_all)


# ── language ────────────────────────────────────────────────────────────────
func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


## The device's language first, then each shipped language in its own name.
func open_language() -> void:
	g.font_fallbacks(true)
	var parts := _sheet("language", I18n.t("Language"), g.menu_button)
	for code in [""] + I18n.offered().map(func(pair: Array) -> String: return pair[0]):
		var key := _key(parts[0], "Lang_%s" % code, _language_name(code), _pick_language.bind(code), "plain", g.state["lang"] == code)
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
