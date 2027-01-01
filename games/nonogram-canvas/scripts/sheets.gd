extends RefCounted
## The sheets over the page: menu with settings, the pictures, one shelf, a mural, the wall of tiles,
## languages, help. Reads and changes the game through `g` (main.gd); owns only its own nodes.

const P = preload("res://scripts/palette.gd")
const Keys = preload("res://scripts/keys.gd")
const Signs = preload("res://scripts/signs.gd")
const Easel = preload("res://scripts/easel.gd")
const I18n = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/picture_books.gd")
const Display = preload("res://scripts/display.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Boards = preload("res://scripts/boards.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Days = preload("res://scripts/days.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

const SUPPORT_URL := "https://runlumi.app/games/nonogram-canvas/"
const PER_ROW := 4
const SHARE := 0.84
const WEEKS_SHOWN := 6
const MURAL_TITLES := {"lighthouse": "title|Lighthouse", "lake": "title|Lake", "window": "title|Window", "harbor": "title|Harbor",
	"balloons": "title|Balloons", "stilllife": "title|Still life"}


## One picture of a shelf: in its frame once it is done, otherwise an empty canvas with its number.
class PictureKey extends Button:
	var mark := "open"
	var index := 0

	func _draw() -> void:
		var side := minf(size.x - 16.0, size.y - 42.0)
		var place := Rect2(Vector2((size.x - side) * 0.5, 8), Vector2(side, side))
		if mark == "done":
			Easel.frame(self, place, 4.0)
			draw_texture_rect(Boards.painting(index), place, false)
		else:
			draw_rect(place, P.CANVAS)
			var n: int = Boards.make(index)["n"]
			for i in range(5, n, 5):
				draw_line(place.position + Vector2(side * i / n, 0), place.position + Vector2(side * i / n, side), P.WEAVE, 1.0)
				draw_line(place.position + Vector2(0, side * i / n), place.position + Vector2(side, side * i / n), P.WEAVE, 1.0)
			draw_rect(place, P.EDGE, false, 1.0)
		Signs.mark(self, mark, Vector2(size.x - 17.0, size.y - 16.0), 9.0)


## One panel of a mural, or one tile of the wall: the picture, or an empty place with a number.
class Panel_ extends Button:
	var picture := -1  # a board, once it is done
	var begun := false
	var here := false
	var joint := 0.0  # the gap around a tile

	func _draw() -> void:
		if picture >= 0:
			draw_texture_rect(Boards.painting(picture), Rect2(Vector2.ZERO, size).grow(-joint), false)
		if begun:
			Signs.mark(self, "begun", size - Vector2(12, 12), 7.0)
		if here:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), P.POINT, false, 4.0)


class Bar extends Control:
	var share := 0.0

	func _draw() -> void:
		draw_style_box(Keys.box(P.CLEAR, P.EDGE, 1, 5), Rect2(Vector2.ZERO, size))
		if share > 0.0:
			var width := maxf(size.y, size.x * share)
			draw_style_box(Keys.box(P.LEAD, P.CLEAR, 0, 5), Rect2(size.x - width if is_layout_rtl() else 0.0, 0, width, size.y))


var g: Control
var layer: Control
var page := ""  # "menu", "pictures", "shelf", "mural", "wall", "language", "help", or "" when none is open
var _return_focus: Control = null
var _scroll: ScrollContainer = null
var _from_pictures := false


func _init(owner: Control) -> void:
	g = owner


# ── frame ───────────────────────────────────────────────────────────────────
func is_open() -> bool:
	return page != ""


func close_all() -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if page == "language":
		g.font_fallbacks()  # the list had borrowed fonts for every script
	page = ""
	_scroll = null
	g.page_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	g.fit_easel.call_deferred()  # Larger text may have changed the room for the canvas
	g.easel.queue_redraw()
	var back_to := _return_focus
	_return_focus = null
	if back_to != null and is_instance_valid(back_to) and back_to.is_visible_in_tree():
		back_to.grab_focus(true)


## Back key: pages opened from another sheet return to it, the others close.
func back() -> void:
	if page == "language":
		open_menu()
	elif page in ["shelf", "mural", "wall"] and _from_pictures:
		open_pictures(_return_focus)
	else:
		close_all()


## Opens an empty sheet with a title and returns [body, foot].
func _sheet(name: String, title: String, return_focus: Control) -> Array:
	_return_focus = null
	close_all()
	page = name
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	g.page_scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # Tab stays in the sheet
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	g.end_stroke()
	g.easel.rest()
	var dim := ColorRect.new()
	dim.color = P.SHADE
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_all())
	layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view: Vector2 = g.get_viewport_rect().size
	var width := minf(view.x - 16.0, 600.0)
	var panel := PanelContainer.new()
	var paper := Keys.box(P.PAPER, P.CLEAR, 0, 12)
	paper.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", paper)
	layer.add_child(panel)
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
	_scroll.custom_minimum_size = Vector2(0, clampf(view.y * SHARE - 130.0, 120.0, 760.0))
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


func _title_px(text: String, room: float) -> int:
	var scale := Display.LARGE_SCALE if Display.large_text else 1.0
	var px := 27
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


func _key(v: Control, node_name: String, text: String, pressed: Callable, kind: String = "paper", chosen: bool = false) -> Button:
	var key := Keys.wide(text, pressed, kind, chosen)
	key.name = node_name
	v.add_child(key)
	return key


func _shelves() -> Dictionary:
	return g.shelf_state if g.on_tile() else g.state


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu() -> void:
	var parts := _sheet("menu", I18n.t("Menu"), g.menu_button)
	var v: VBoxContainer = parts[0]
	if g.on_tile():
		_key(v, "BoardsKey", I18n.t("Back to the boards"), func() -> void:
			close_all()
			g.close_tile(), "lead")
	_key(v, "BooksKey", I18n.t("Books"), func() -> void: open_pictures(g.menu_button))
	if not g.on_tile() or g.tile_date != Daily.today():  # after midnight a new tile is ready
		_key(v, "DailyKey", I18n.t("Today's board"), _open_today)
	_text(v, g.day_text(Daily.today()))
	_heading(v, I18n.t("Settings"))
	v.add_child(_switch("ReduceMotionToggle", "Reduce motion", g.motion.reduced_motion, g.set_reduced_motion))
	Feedback.attach_toggles(g)
	_localize_switches(v)
	_key(v, "LanguageKey", I18n.t("Language: %s") % _language_name(g.lang), open_language)
	_text(v, g.TITLE, true).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_text(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."))
	_key(v, "SupportKey", I18n.t("Support"), func() -> void: open_url(SUPPORT_URL))
	_close_key(parts[1], I18n.t("Close"), close_all)


func _open_today() -> void:
	close_all()
	g.open_tile(Daily.today())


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


## On: a filled track with the knob at the far end; off: an outlined track. The two differ without color.
static func _switch_icon(on: bool, mirrored: bool = false) -> ImageTexture:
	const W := 104
	const H := 60
	var image := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var knob_x := W - 30.0 if on != mirrored else 30.0
	for y in H:
		for x in W:
			var p := Vector2(x + 0.5, y + 0.5)
			var edge := 28.0 - p.distance_to(Vector2(clampf(p.x, 30.0, W - 30.0), H * 0.5))
			var knob := 18.0 - p.distance_to(Vector2(knob_x, H * 0.5))
			var color := P.LEAD if on else (P.INK if edge < 5.0 else P.PAPER_CARD)
			if knob > 0.0:
				color = color.lerp(P.ON_LEAD if on else P.INK, clampf(knob, 0.0, 1.0))
			color.a = clampf(edge, 0.0, 1.0)
			image.set_pixel(x, y, color)
	image.resize(52, 30, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


## The shared switches bring English text for screen readers: say it in the game's language.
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


# ── pictures ────────────────────────────────────────────────────────────────
static func mural_name(mural: int) -> String:
	return I18n.t(MURAL_TITLES[Art.MURAL_NAMES[mural]])


## Everything there is to paint. All of it is open from the first minute.
func open_pictures(return_focus: Control = null) -> void:
	var parts := _sheet("pictures", I18n.t("Books"), return_focus)
	var v: VBoxContainer = parts[0]
	_text(v, I18n.t("Every board is open. Start where you like."))
	var here := -1 if g.on_tile() else Boards.shelf_of(int(_shelves()["level"]))
	for shelf in [Boards.SMALL, Boards.MEDIUM, Boards.LARGE]:
		_shelf_key(v, shelf, Boards.shelf_name(shelf), Boards.first_of(shelf), Boards.SIZES[shelf], open_shelf.bind(shelf, return_focus), here == shelf)
	_heading(v, Boards.shelf_name(Boards.MURALS))
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	for mural in Boards.mural_count():
		row.add_child(_mural_key(mural, return_focus))
	_heading(v, I18n.t("wall|Tiles"))
	_key(v, "WallKey", I18n.t("See the wall"), open_wall.bind(return_focus, true))
	for line in [Milestones.badges_text(Boards.COUNT), Milestones.next_text(Boards.COUNT)]:
		if not str(line).is_empty():
			_text(v, str(line))
	_close_key(parts[1], I18n.t("Close"), close_all)


func _shelf_key(v: Control, shelf: int, title: String, first: int, count: int, pressed: Callable, here: bool) -> void:
	var done := Progress.done_between(_shelves(), first, count)
	var key := _key(v, "Book%d" % shelf, title, pressed, "paper", here)
	key.accessibility_name = "%s. %s" % [title, I18n.t("Boards done: %d of %d") % [done, count]]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var bar := Bar.new()
	bar.share = float(done) / count
	bar.custom_minimum_size.y = 10
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var number := _text(row, "%d / %d" % [done, count])
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	number.size_flags_horizontal = Control.SIZE_SHRINK_END


## A mural on its key: the panels that are done, the others still bare.
class MuralKey extends Button:
	var mural := 0
	var done: Array = []

	func _draw() -> void:
		var high := size.y - 40.0
		var place := Rect2(Vector2((size.x - high * 0.75) * 0.5, 9), Vector2(high * 0.75, high))
		Easel.frame(self, place, 4.0)
		draw_rect(place, P.CANVAS)
		var side := place.size.x / Boards.MURAL_ROW
		for i in Boards.PER_MURAL:
			var spot := Rect2(place.position + Vector2(i % Boards.MURAL_ROW, i / Boards.MURAL_ROW) * side, Vector2(side, side))
			if i in done:
				draw_texture_rect(Boards.painting(Boards.mural_first(mural) + i), spot, false)
			else:
				draw_rect(spot, P.WEAVE, false, 1.0)


func _mural_key(mural: int, return_focus: Control) -> Button:
	var key := MuralKey.new()
	key.name = "Mural%d" % mural
	key.mural = mural
	key.done = _panels_done(mural)
	key.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	key.text = "%d/%d" % [key.done.size(), Boards.PER_MURAL]
	key.accessibility_name = "%s. %s" % [mural_name(mural), I18n.t("Boards done: %d of %d") % [key.done.size(), Boards.PER_MURAL]]
	key.custom_minimum_size = Vector2(88, 150)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.mouse_filter = Control.MOUSE_FILTER_PASS
	Keys.dress(key, P.PAPER_CARD, P.INK, P.EDGE, 1)
	_low_text(key, 118.0)
	key.pressed.connect(open_mural.bind(mural, return_focus, true))
	return key


## Puts a key's text at its foot, under what is drawn on it.
func _low_text(key: Button, top: float) -> void:
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = key.get_theme_stylebox(item).duplicate()
		box.content_margin_left = 4.0
		box.content_margin_right = 4.0
		box.content_margin_top = top
		box.content_margin_bottom = 2.0
		key.add_theme_stylebox_override(item, box)
	key.add_theme_font_size_override("font_size", 17)


func open_shelf(shelf: int, return_focus: Control = null) -> void:
	var parts := _sheet("shelf", Boards.shelf_name(shelf), return_focus)
	_from_pictures = true
	var v: VBoxContainer = parts[0]
	var first := Boards.first_of(shelf)
	_text(v, I18n.t("Boards done: %d of %d") % [Progress.done_between(_shelves(), first, Boards.SIZES[shelf]), Boards.SIZES[shelf]], true)
	var here: Control = null
	var grid := GridContainer.new()
	grid.columns = PER_ROW
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for i in range(first, first + Boards.SIZES[shelf]):
		var mark: String = g.mark_of(i)
		var key := _picture_key(i, mark)
		grid.add_child(key)
		if mark.begins_with("here"):
			here = key
	_close_key(parts[1], I18n.t("Back"), open_pictures.bind(return_focus))
	_show_place.call_deferred(here)


func _picture_key(index: int, mark: String) -> PictureKey:
	var key := PictureKey.new()
	key.name = "Board%d" % (index + 1)
	key.index = index
	key.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var here := mark.begins_with("here")
	key.mark = mark.trim_prefix("here_")
	key.text = str(Boards.number_of(index))
	key.custom_minimum_size = Vector2(66, 104)
	key.mouse_filter = Control.MOUSE_FILTER_PASS
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Keys.dress(key, P.PAPER_CARD, P.INK, P.LEAD if here else P.EDGE, 3 if here else 1)
	_low_text(key, 74.0)
	key.alignment = HORIZONTAL_ALIGNMENT_LEFT
	key.accessibility_name = _spoken(key.mark) % Boards.number_of(index)
	key.pressed.connect(func() -> void:
		close_all()
		g.open_board(index))
	return key


func _spoken(mark: String) -> String:
	return I18n.t({"done": "Board %d, done", "begun": "Board %d, begun", "open": "Board %d, open"}[mark])


func _show_place(key: Control) -> void:
	if page != "shelf" or not is_instance_valid(_scroll) or not is_instance_valid(key):
		return
	await g.get_tree().process_frame
	if page == "shelf" and is_instance_valid(_scroll) and is_instance_valid(key):
		_scroll.scroll_vertical = int(key.global_position.y - _scroll.global_position.y + _scroll.scroll_vertical - _scroll.size.y * 0.4)


# ── mural ───────────────────────────────────────────────────────────────────
func _panels_done(mural: int) -> Array:
	return range(Boards.PER_MURAL).filter(func(i: int) -> bool: return Progress.is_done(_shelves(), Boards.mural_first(mural) + i))


## A large painting of twelve panels; a panel that is not done is a bare place with its number.
func open_mural(mural: int, return_focus: Control = null, from_pictures: bool = false) -> void:
	var parts := _sheet("mural", mural_name(mural), return_focus)
	_from_pictures = from_pictures
	var v: VBoxContainer = parts[0]
	var done := _panels_done(mural)
	_text(v, I18n.t("The mural is done.") if done.size() == Boards.PER_MURAL else I18n.t("Boards done: %d of %d") % [done.size(), Boards.PER_MURAL], true)
	var view: Vector2 = g.get_viewport_rect().size
	var side := floorf(clampf(minf((minf(view.x - 16.0, 600.0) - 62.0) / Boards.MURAL_ROW, (_scroll.custom_minimum_size.y - 62.0) / 4.0), 64.0, 150.0))
	var center := CenterContainer.new()
	v.add_child(center)
	var wood := PanelContainer.new()
	var style := Keys.box(P.WOOD, P.WOOD_DARK, 2, 2)
	style.set_content_margin_all(9.0)
	wood.add_theme_stylebox_override("panel", style)
	center.add_child(wood)
	var grid := GridContainer.new()
	grid.columns = Boards.MURAL_ROW
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	wood.add_child(grid)
	for i in Boards.PER_MURAL:
		var index := Boards.mural_first(mural) + i
		var mark: String = g.mark_of(index)
		var panel := _place(str(i + 1), side, index if i in done else -1)
		panel.name = "Panel%d" % (i + 1)
		panel.begun = mark.ends_with("begun")
		panel.accessibility_name = _spoken(mark.trim_prefix("here_")) % (i + 1)
		panel.pressed.connect(func() -> void:
			close_all()
			g.open_board(index))
		grid.add_child(panel)
	var next := range(Boards.PER_MURAL).filter(func(i: int) -> bool: return not i in done)
	if not next.is_empty() and not from_pictures:
		var at := int(_shelves()["level"]) - Boards.mural_first(mural)
		var later := next.filter(func(i: int) -> bool: return i > at)
		var to: int = (later if not later.is_empty() else next)[0]
		var key := Keys.wide(I18n.t("Next"), func() -> void:
			close_all()
			g.open_board(Boards.mural_first(mural) + to), "lead", false, 20)
		key.name = "NextPanelKey"
		parts[1].add_child(key)
	_close_key(parts[1], I18n.t("Back") if from_pictures else I18n.t("Close"), open_pictures.bind(return_focus) if from_pictures else close_all)
	if parts[1].has_node("NextPanelKey"):
		parts[1].get_node("NextPanelKey").grab_focus(true)


func _place(text: String, side: float, picture: int) -> Panel_:
	var place := Panel_.new()
	place.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	place.picture = picture
	place.text = "" if picture >= 0 else text
	place.custom_minimum_size = Vector2(side, side)
	place.mouse_filter = Control.MOUSE_FILTER_PASS
	place.add_theme_font_size_override("font_size", 17)
	Keys.dress(place, P.CANVAS, P.INK, P.WEAVE, 1)
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = place.get_theme_stylebox(item).duplicate()
		box.set_content_margin_all(1.0)
		box.set_corner_radius_all(0)
		place.add_theme_stylebox_override(item, box)
	return place


# ── wall of tiles ───────────────────────────────────────────────────────────
## A tile for every day, a week in each row, this week at the top. Days that were left out stay open: one
## can paint them whenever one likes.
func open_wall(return_focus: Control = null, from_pictures: bool = false) -> void:
	var parts := _sheet("wall", I18n.t("wall|Tiles"), return_focus)
	_from_pictures = from_pictures
	var v: VBoxContainer = parts[0]
	_text(v, I18n.t("A new tile for the wall every day. Earlier days stay open."))
	_text(v, g.day_text(Daily.today()), true)
	var today := Daily.today()
	var monday := Days.shifted(today, -Days.weekday(today))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	v.add_child(grid)
	var side := floorf((minf(g.get_viewport_rect().size.x - 16.0, 600.0) - 46.0) / 7.0)
	for week in _weeks(today):
		for day in 7:
			var date := Days.shifted(monday, day - week * 7)
			if date > today:
				var wait := Control.new()
				wait.custom_minimum_size = Vector2(side, side)
				grid.add_child(wait)
				continue
			var done: bool = date in g.days["done"]
			var tile := _place(str(int(date.split("-")[2])), side, Boards.day_index(date) if done else -1)
			tile.name = "Tile_" + date
			tile.joint = 1.0
			tile.begun = not done and g.days["kept"].has(date)
			tile.here = date == today and not done
			tile.accessibility_name = "%s. %s" % [g.short_date(date), I18n.t("Board done") if done else I18n.t("Open board")]
			tile.pressed.connect(func() -> void:
				close_all()
				g.open_tile(date))
			grid.add_child(tile)
	if g.on_tile():
		_key(parts[1], "BoardsKey", I18n.t("Back to the boards"), func() -> void:
			close_all()
			g.close_tile(), "lead")
	_close_key(parts[1], I18n.t("Back") if from_pictures else I18n.t("Close"), open_pictures.bind(return_focus) if from_pictures else close_all)


## Six weeks, or as many as it takes to show every tile that is done or begun, a year at most.
func _weeks(today: String) -> int:
	var first := today
	for date in g.days["done"] + g.days["kept"].keys():
		first = date if date < first else first
	var span := (Time.get_unix_time_from_datetime_string(today + "T12:00:00") - Time.get_unix_time_from_datetime_string(first + "T12:00:00")) / 604800.0
	return clampi(int(span) + 2, WEEKS_SHOWN, 53)


# ── language ────────────────────────────────────────────────────────────────
func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


func open_language() -> void:
	g.font_fallbacks(true)
	var parts := _sheet("language", I18n.t("Language"), g.menu_button)
	for code in [""] + I18n.offered().map(func(pair: Array) -> String: return pair[0]):
		var key := _key(parts[0], "Lang_%s" % code, _language_name(code), _pick_language.bind(code), "paper", g.lang == code)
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
