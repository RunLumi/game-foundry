extends RefCounted
## The play screen fits the window and nothing scrolls. Buttons and the sentence keep their size; the table gets
## the rest.

const Display = preload("res://scripts/kit/display.gd")

const SHORT_PX := 700.0
const TALL := {"sep": 8, "top": 6, "bottom": 8}
const SHORT := {"sep": 5, "top": 2, "bottom": 4}
const SENT_PX := 18
const INSET := 10.0
const PLATE := 16.0  # the plate under the sentence, both sides


static func apply(host: Node) -> void:
	if host.table_view == null or host.page == null or host.go_btn == null or host.scroll == null or host.sentence_row == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var use := Vector2(view.x + host.scroll.offset_right - host.scroll.offset_left, view.y + host.scroll.offset_bottom - host.scroll.offset_top)
	var k: Dictionary = SHORT if use.y < SHORT_PX or Display.large_text else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	fit_title(host, use.x)
	fit_actions(host, use.x)
	fit_sentence(host, use.x)
	var others: float = float(k["top"]) + float(k["bottom"]) + float(k["sep"]) * 5.0
	for c in [host.header_row, host.sentence_row, host.face_row, host.count_row, host.action_row]:
		others += (c as Control).get_combined_minimum_size().y
	host.table_view.px = shown(17)
	host.table_view.custom_minimum_size.y = floorf(use.y - others)
	host.table_view.size.y = host.table_view.custom_minimum_size.y
	host.table_view.queue_redraw()


## The name of the game gets what "?", the log book and Menu leave.
static func fit_title(host, width: float) -> void:
	var room: float = width - 2.0 * INSET - 52.0 * 2.0 - 6.0 * 3.0 - host.menu_btn.get_combined_minimum_size().x
	var px := 28
	while px > 16 and host.f_title.get_string_size(host.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room:
		px -= 1
	font_px(host.title, px)


## Three buttons in a row, each as wide as its words need; the words shrink together, never under 16 px as drawn.
static func fit_actions(host, width: float) -> void:
	var row: Array = [host.doubt_btn, host.spot_btn, host.go_btn].filter(func(b: Button) -> bool: return b.visible)
	var room := width - 2.0 * INSET - 7.0 * (row.size() - 1)
	var px := SENT_PX
	while true:
		var need := 0.0
		for b in row:
			need += _longest(host.f_ui_bold, b.text, shown(px)) + 20.0
		if need <= room or shown(px - 1) < 16:
			break
		px -= 1
	for b in row:
		font_px(b, px)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_constant_override("line_spacing", -4)
		b.custom_minimum_size.x = maxf(80.0, _longest(host.f_ui_bold, b.text, shown(px)) + 20.0)


## The width of the longest word: a button may set its words on two lines.
static func _longest(font: Font, text: String, px: int) -> float:
	var w := 0.0
	for word in text.split(" ", false):
		w = maxf(w, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return w


## The sentence keeps the room of two lines, so nothing jumps when it changes.
static func fit_sentence(host, width: float) -> void:
	var room := width - 2.0 * INSET - PLATE
	var px := SENT_PX
	while shown(px - 1) >= 16 and host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, room, shown(px)).y > host.f_ui.get_height(shown(px)) * 2.2:
		px -= 1
	font_px(host.sentence, px)
	_balance(host, room, shown(px))
	host.sentence.custom_minimum_size.y = maxf(2.0 * host.f_ui.get_height(shown(17)), room_for(host.f_ui, host.sentence.text, room, shown(px), 0)) + 2.0


## Two lines of about the same length instead of a last word on its own.
static func _balance(host, room: float, px: int) -> void:
	var tall: float = room_for(host.f_ui, host.sentence.text, room, px, 0)
	var w := room
	while w > room * 0.55 and room_for(host.f_ui, host.sentence.text, w - 8.0, px, 0) <= tall and host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, px).y <= tall:
		w -= 8.0
	var box: StyleBox = host.sentence.get_parent().get_theme_stylebox("panel")
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, PLATE / 2.0 + floorf((room - w) / 2.0))


## What a label needs for all lines of a text. A label counts every line at the font's full height, which is
## more than get_multiline_string_size() says; a line without that room is not drawn at all.
static func room_for(font: Font, text: String, width: float, px: int, leading: int) -> float:
	var lines := TextParagraph.new()
	lines.width = width
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	lines.add_string(text, font, px)
	var tall := 0.0
	for i in lines.get_line_count():
		# Letters from a fallback font (Japanese, Korean, Hindi) can be taller than this font's own line.
		tall += ceilf(maxf(font.get_height(px), lines.get_line_ascent(i) + lines.get_line_descent(i)))
	return tall + (lines.get_line_count() - 1) * leading


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	if label.get_meta(&"_display_px", 0) == px and label.get_theme_font_size(&"font_size") == shown(px):
		return  # nothing to lay out again
	label.set_meta(&"_display_px", px)
	label.add_theme_font_size_override(&"font_size", shown(px))


static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
