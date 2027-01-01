extends VBoxContainer
## The list beside the page: an index tab for every length, and the words of the chosen length as printed lines.
## A used word is struck out in pencil and stays readable. Reports taps; main.gd decides.

signal word_pressed(word: int)
signal length_pressed(letters: int)

const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")

const TAB := 46.0
const LINE := 46.0  # at least; lines grow where a tall screen leaves room
const TALLEST := 62.0

var host = null
var tabs: HBoxContainer
var scroll: ScrollContainer
var grid: GridContainer
var words := {}  # word -> Button
var tab_of := {}  # letters -> Button
var wide := 355.0
var _shown := []  # [paper, letters] the buttons were made for


func build(h) -> void:
	host = h
	add_theme_constant_override("separation", 4)
	tabs = HBoxContainer.new()
	tabs.layout_direction = Control.LAYOUT_DIRECTION_LTR
	tabs.add_theme_constant_override("separation", 4)
	add_child(tabs)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	grid = GridContainer.new()
	grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(grid)


func lengths() -> Array:
	var out: Array = []
	for w in host.paper["words"]:
		if not w.length() in out:
			out.append(w.length())
	return out


func show_list() -> void:
	var now: int = host.length
	var had := _has_focus()
	if _shown != [host.paper["id"], now]:
		_make(now)
	else:
		had = false
	var fit: Array = host.fitting()
	var some := false
	for w in words:
		var b: Button = words[w]
		var used: bool = w in host.placed
		b.visible = used or w in fit or not host.data["fits"]
		some = some or b.visible
		b.set_meta(&"used", used)
		b.set_meta(&"here", host.placed[host.chosen] == w)
		var ink: Color = host.pal["soft"] if used else host.pal["ink"]
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, ink)
		var word: String = host.paper["words"][w]
		b.accessibility_name = I18n.t("%s, used") % word if used else word
		b.queue_redraw()
	for n in tab_of:
		var left := 0
		for w in host.paper["words"].size():
			left += int(host.paper["words"][w].length() == n and not w in host.placed)
		var t: Button = tab_of[n]
		t.set_meta(&"left", left)
		t.accessibility_name = host.say_length(n) + ", " + I18n.t("%d left") % left
		t.queue_redraw()
	if had:
		_take_focus.call_deferred()


func _has_focus() -> bool:
	var at := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return at != null and is_ancestor_of(at)


## The list was made anew under somebody who uses keys: go on at its first unused word.
func _take_focus() -> void:
	if not is_visible_in_tree():
		return
	for w in words:
		var b: Button = words[w]
		if b.visible and not b.get_meta(&"used", false):
			b.grab_focus(not host.using_keys)
			return
	if tab_of.has(host.length):
		(tab_of[host.length] as Button).grab_focus(not host.using_keys)


func _make(n: int) -> void:
	_shown = [host.paper["id"], n]
	for c in grid.get_children() + tabs.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	words = {}
	tab_of = {}
	var all := lengths()
	tabs.visible = all.size() > 1
	for k in all:
		_tab(k, k == n)
	for w in host.paper["words"].size():
		if host.paper["words"][w].length() == n:
			_word(w)
	scroll.scroll_vertical = 0
	fit_columns()


func _tab(n: int, on: bool) -> void:
	var b := Button.new()
	b.text = str(n)
	b.custom_minimum_size = Vector2(44, TAB)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pal: Dictionary = host.pal
	var up := Look.box(pal["marker"] if on else pal["panel"], 9, pal["ink"] if on else pal["guide"], 2 if on else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(2, 0, 2, 9))
	Look.dress(b, {"normal": up, "hover": up, "pressed": up, "focus": Look.focus_ring(pal["ring"], 9),
		"ink": pal["on_marker"] if on else pal["ink"]}, host.f_ui_bold, 20)
	b.draw.connect(func() -> void:
		# what is left, as short strokes under the number; none left is a check mark
		var left: int = b.get_meta(&"left", 0)
		var ink: Color = pal["on_marker"] if on else pal["ink"]
		var y := b.size.y - 9.0
		if left == 0:
			b.draw_polyline(PackedVector2Array([Vector2(b.size.x / 2 - 6, y - 1), Vector2(b.size.x / 2 - 2, y + 3), Vector2(b.size.x / 2 + 6, y - 5)]), ink, 2.2, true)
			return
		var k := mini(left, 9)
		for i in k:
			var x := b.size.x / 2 + (i - (k - 1) / 2.0) * 4.0
			b.draw_line(Vector2(x, y - 3), Vector2(x, y + 3), ink, 1.8, true))
	b.pressed.connect(func() -> void: length_pressed.emit(n))
	tabs.add_child(b)
	tab_of[n] = b


func _word(w: int) -> void:
	var b := Button.new()
	b.text = host.paper["words"][w]
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(0, LINE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pal: Dictionary = host.pal
	var line := Look.box(Color(pal["panel"], 0.0), 6, pal["guide"], 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 2, 4, 2))
	line.border_width_bottom = 1
	var down := Look.box(pal["marker"], 6, pal["marker_edge"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(4, 2, 4, 2))
	Look.dress(b, {"normal": line, "hover": line, "pressed": down, "focus": Look.focus_ring(pal["ring"], 6), "ink": pal["ink"]},
		host.f_digit if host.numbers else host.f_word, 21)
	b.add_theme_color_override("font_pressed_color", pal["on_marker"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_marker"])
	b.draw.connect(func() -> void:
		if b.get_meta(&"used", false):
			var wide := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x / 2.0 + 5.0
			var mid := b.size / 2.0
			b.draw_polyline(PackedVector2Array([mid + Vector2(-wide, 3), mid + Vector2(-wide * 0.3, -1), mid + Vector2(wide * 0.4, 1), mid + Vector2(wide, -3)]), pal["soft"], 2.4, true))
	b.pressed.connect(func() -> void: word_pressed.emit(w))
	grid.add_child(b)
	words[w] = b


## As many columns as the widest word allows, at least two, and lines as tall as the room allows.
func fit_lines(width: float, room: float) -> void:
	wide = width  # of the window: this list could already be stretched by its own words
	_px(21)
	fit_columns()
	var rows := ceilf(float(words.size()) / grid.columns)
	var left := room - (TAB + 6.0 if tabs.visible else 0.0) - rows * 2.0
	var tall := clampf(floorf(left / maxf(rows, 1.0)), LINE, TALLEST)
	var columns := grid.columns
	for w in words:
		(words[w] as Button).custom_minimum_size.y = tall
	_px(int(remap(tall, LINE, TALLEST, 21, 25)))
	fit_columns()
	if grid.columns < columns:
		_px(21)
		grid.columns = columns


## The size of the words, smaller when two of them would not stand side by side.
func _px(px: int) -> void:
	if words.is_empty():
		return
	var longest: Button = words.values()[-1]
	while Fit.shown(px - 1) >= 16:
		var longest_px := 0.0
		for w in words:
			longest_px = maxf(longest_px, longest.get_theme_font("font").get_string_size(words[w].text, HORIZONTAL_ALIGNMENT_LEFT, -1, Fit.shown(px)).x)
		if longest_px * 2.0 + 24.0 <= wide:
			break
		px -= 1
	for w in words:
		Fit.font_px(words[w], px)


func fit_columns() -> void:
	var widest := 44.0
	for w in words:
		widest = maxf(widest, (words[w] as Button).get_combined_minimum_size().x)
	grid.columns = clampi(int((wide + 6.0) / (widest + 6.0)), 1, maxi(1, mini(6, words.size())))
