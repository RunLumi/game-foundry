extends RefCounted
## The play screen fits the window with nothing scrolling but the table itself. The tiles in the hand keep
## their size and get two or three rows; the table gets the rest.

const Display = preload("res://scripts/kit/display.gd")
const Rack = preload("res://scripts/rack_view.gd")

const SHORT_PX := 700.0
const TALL := {"sep": 8, "top": 6, "bottom": 8}
const SHORT := {"sep": 5, "top": 2, "bottom": 4}
const TABLE_MIN := 150.0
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
	fit_chips(host, use.x)
	fit_go(host, use.x)
	fit_sentence(host, use.x)
	var others: float = float(k["top"]) + float(k["bottom"]) + float(k["sep"]) * 4.0
	for c in [host.header_row, host.sentence_row, host.action_row]:
		others += (c as Control).get_combined_minimum_size().y
	var tiles: int = host.rack.ids.size()
	var columns := Rack.columns_for(use.x - 2.0 * INSET)
	var rows := 2 if tiles <= 2 * columns else 3
	while rows > 1 and use.y - others - Rack.height_for(rows) < TABLE_MIN:
		rows -= 1
	_share(host, rows, use.y - others)
	if rows > 1 and tiles <= columns and host.table_view.content > host.table_view.size.y:
		_share(host, 1, use.y - others)  # a full table gets the row that the hand no longer needs


static func _share(host, rows: int, room: float) -> void:
	host.rack.rows = rows
	host.rack.custom_minimum_size.y = Rack.height_for(rows)
	host.rack.fill(host.rack.ids)
	host.table_view.custom_minimum_size.y = floorf(room - Rack.height_for(rows))
	host.table_view.size.y = host.table_view.custom_minimum_size.y
	host.table_view.relay()


## Up to three players beside "?" and Menu.
static func fit_chips(host, width: float) -> void:
	var n: int = host.chips.size()
	font_px(host.menu_btn, SENT_PX if n < 3 else 16 if not Display.large_text else 13)
	var others: float = host.help_btn.get_combined_minimum_size().x + host.menu_btn.get_combined_minimum_size().x
	for c in host.chips:
		c.fit(floorf((width - 2.0 * INSET - others - 6.0 * (n + 2)) / n))


## Long words on the main button are set smaller, never under 16 px as drawn; then on two lines.
static func fit_go(host, width: float) -> void:
	var room := width - 2.0 * INSET - 60.0 - 52.0 * 2.0 - 7.0 * 3.0 - 22.0
	var px := SENT_PX
	while shown(px - 1) >= 16 and host.f_ui_bold.get_string_size(host.go_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > room:
		px -= 1
	font_px(host.go_btn, px)
	host.go_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.go_btn.add_theme_constant_override("line_spacing", -4)


## The sentence keeps the room of two lines, so nothing jumps when it changes.
static func fit_sentence(host, width: float) -> void:
	var room := width - 2.0 * INSET - PLATE
	var px := SENT_PX
	while shown(px - 1) >= 16 and host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, room, shown(px)).y > host.f_ui.get_height(shown(px)) * 2.2:
		px -= 1
	font_px(host.sentence, px)
	host.sentence.custom_minimum_size.y = maxf(2.0 * host.f_ui.get_height(shown(17)), room_for(host.f_ui, host.sentence.text, room, shown(px), 0)) + 2.0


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
