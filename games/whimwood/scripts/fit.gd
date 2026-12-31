extends RefCounted
## The play screen fits the window with nothing scrolling. The board gets all the height the drawers can
## spare; what is left over makes the drawer deeper.

const Display = preload("res://scripts/kit/display.gd")
const Screen = preload("res://scripts/screen.gd")
const Board = preload("res://scripts/board.gd")

const SHORT_PX := 700.0
const TALL := {"sep": 8, "top": 6, "bottom": 8}
const SHORT := {"sep": 5, "top": 2, "bottom": 4}
const SIDE := 8.0
const DRAWER_MIN := 74.0
const DRAWER_MAX := 132.0
const MIN_UNIT := 0.58  # only a short screen with Larger text comes near it
const MAX_UNIT := 2.4
const TITLE_PX := 24
const TITLE_MIN_PX := 13
const SENT_PX := 18
const INSET := 12.0


static func apply(host: Node) -> void:
	if host.board == null or host.page == null or host.next_btn == null or host.scroll == null or host.sentence_row == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var use := Vector2(view.x + host.scroll.offset_right - host.scroll.offset_left, view.y + host.scroll.offset_bottom - host.scroll.offset_top)
	var k: Dictionary = SHORT if use.y < SHORT_PX or Display.large_text else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	fit_buttons(host, use.x)
	fit_sentence(host, use.x)
	fit_title(host, use.x)
	var others: float = float(k["top"]) + float(k["bottom"]) + float(k["sep"]) * (5.0 if host.tab_row.visible else 3.0)
	for c in [host.header_row, host.sentence_row, host.tab_row, host.action_row]:
		if c.visible:
			others += (c as Control).get_combined_minimum_size().y
	var one := Board.dims(1.0)
	var rims := 2.0 * Board.RIM
	var deep := DRAWER_MIN if host.drawer_row.visible else 0.0
	var u := minf((use.x - 2.0 * SIDE - rims) / (one.x - rims), (use.y - others - deep - rims) / (one.y - rims))
	u = clampf(floorf(u * 200.0) / 200.0, MIN_UNIT, MAX_UNIT)
	host.board.set_unit(u)
	if not host.drawer_row.visible:
		# Finished: what is left goes round the picture's last line, and the page stands in the middle.
		var spare := maxf(0.0, use.y - others - host.board.custom_minimum_size.y)
		host.sentence.custom_minimum_size.y += minf(spare * 0.6, 110.0)
		host.margin.add_theme_constant_override("margin_top", int(float(k["top"]) + maxf(0.0, spare - minf(spare * 0.6, 110.0)) / 2.0))
		return
	var tall := clampf(floorf(use.y - others - host.board.custom_minimum_size.y), DRAWER_MIN, DRAWER_MAX)
	if host.drawer.custom_minimum_size.y != tall or host.drawer.unit != u:
		host.drawer.custom_minimum_size.y = tall
		host.drawer.unit = u
		host.drawer.relay()
	host.hand.unit = u


## Long words side by side are set smaller together, never under 16 px as drawn.
static func fit_buttons(host, width: float) -> void:
	var shown_ones: Array = [host.hint_btn, host.picture_btn, host.shelf_btn].filter(func(b: Button) -> bool: return b.visible)
	var px := SENT_PX
	while true:
		var need := 2.0 * INSET + 8.0 * (shown_ones.size() - 1)
		for b in shown_ones:
			need += maxf(60.0, host.f_ui_bold.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x + 22.0)
		if need <= width or shown(px - 1) < 16:
			break
		px -= 1
	for b in shown_ones:
		font_px(b, px)
	font_px(host.next_btn, SENT_PX)


## The sentence keeps its room, so nothing jumps when it changes: one line on a short screen when it
## fits, else two.
static func fit_sentence(host, width: float) -> void:
	var room := width - 2.0 * INSET
	var last: bool = host.is_done()
	var px := SENT_PX + (4 if last else 0)
	var font: Font = host.f_title if last else host.f_ui
	host.sentence.add_theme_font_override("font", font)
	while true:
		var tall: float = font.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, room, shown(px)).y
		var line: float = font.get_height(shown(px))
		if tall <= line * 2.2 or shown(px - 1) < 16:
			font_px(host.sentence, px)
			host.sentence.custom_minimum_size.y = maxf(2.0 * host.f_ui.get_height(shown(16)), room_for(font, host.sentence.text, room, shown(px), 0)) + 2.0
			return
		px -= 1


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


## The title stays beside the "?" and Menu buttons: smaller, then on two lines, never under 16 px as drawn.
static func fit_title(host, width: float) -> void:
	var text: String = host.title_label.text
	var avail: float = width - 2.0 * INSET - 2.0 * 8.0 - 2.0 - host.help_btn.get_combined_minimum_size().x - host.menu_btn.get_combined_minimum_size().x
	var px := TITLE_PX
	while px > TITLE_MIN_PX and shown(px - 1) >= 16:
		var need: Vector2 = host.f_title.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, avail, shown(px))
		var line: float = host.f_title.get_height(shown(px))
		if need.y <= line * (1.2 if px > 19 else 2.2) and need.x <= avail:
			break
		px -= 1
	font_px(host.title_label, px)
	host.title_label.custom_minimum_size.y = maxf(52.0, room_for(host.f_title, text, avail, shown(px), Screen.TITLE_LEADING) + 5.0)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	if label.get_meta(&"_display_px", 0) == px and label.get_theme_font_size(&"font_size") == shown(px):
		return  # called every frame: nothing to lay out again
	label.set_meta(&"_display_px", px)
	label.add_theme_font_size_override(&"font_size", shown(px))


static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
