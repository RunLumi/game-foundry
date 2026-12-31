extends RefCounted
## The play screen fits the window with nothing scrolling. The table takes all the width or height it
## can get; the crowd on the boardwalk gets what is left above it, at least CROWD_MIN.

const Display = preload("res://scripts/kit/display.gd")
const TableView = preload("res://scripts/table_view.gd")

const SHORT_PX := 700.0
const TALL := {"sep": 8, "action": 52.0, "top": 6, "bottom": 10}
const SHORT := {"sep": 4, "action": 52.0, "top": 2, "bottom": 5}
const CROWD_MIN := 34.0
const CROWD_MAX := 150.0
const SIDE := 5.0
const MIN_UNIT := 2.35  # a bird is then 40 px wide
const MAX_UNIT := 6.0
const TITLE_PX := 24
const TITLE_MIN_PX := 13
const SENT_PX := 18
const HEADER_GAPS := 8.0 * 2.0 + 2.0 * 14.0 + 2.0


static func apply(host: Node) -> void:
	if host.view == null or host.page == null or host.next_btn == null or host.scroll == null or host.sentence_row == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var use := Vector2(view.x + host.scroll.offset_right - host.scroll.offset_left, view.y + host.scroll.offset_bottom - host.scroll.offset_top)
	var k: Dictionary = SHORT if use.y < SHORT_PX or Display.large_text else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	for b in [host.again_btn, host.pier_btn, host.next_btn]:
		b.custom_minimum_size.y = k["action"]
	fit_buttons(host, use.x)
	fit_sentence(host, use.x)
	fit_title(host, use.x)
	var others: float = float(k["top"]) + float(k["bottom"]) + float(k["sep"]) * 4.0
	for c in [host.page.get_child(0), host.sentence_row, host.action_row]:
		others += (c as Control).get_combined_minimum_size().y
	var one := TableView.dims(1.0)
	var u := minf((use.x - 2.0 * SIDE) / one.x, (use.y - others - CROWD_MIN) / one.y)
	u = clampf(floorf(u * 50.0) / 50.0, MIN_UNIT, MAX_UNIT)
	host.view.set_unit(u)
	var left: float = use.y - others - host.view.custom_minimum_size.y
	var tall := clampf(floorf(left), 0.0, CROWD_MAX)
	if host.crowd.custom_minimum_size.y != tall:
		host.crowd.custom_minimum_size.y = tall
		host.crowd.queue_redraw()


## Three long words side by side are set smaller together, never under 16 px as drawn.
static func fit_buttons(host, width: float) -> void:
	var shown_ones: Array = [host.again_btn, host.pier_btn, host.next_btn].filter(func(b: Button) -> bool: return b.visible)
	var px := SENT_PX
	while true:
		var need := 2.0 * 14.0 + 8.0 * (shown_ones.size() - 1)
		for b in shown_ones:
			need += maxf(60.0, host.f_ui_bold.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x + 26.0)
		if need <= width or shown(px - 1) < 16:
			break
		px -= 1
	for b in shown_ones:
		font_px(b, px)


## The sentence keeps two lines, so nothing jumps when it changes. A longer one is set smaller, never
## under 16 px as drawn; what still does not fit gets a third line.
static func fit_sentence(host, width: float) -> void:
	var room := width - 2.0 * 14.0
	var px := SENT_PX
	while true:
		var tall: float = host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, room, shown(px)).y
		var line: float = host.f_ui.get_height(shown(px))
		if tall <= line * 2.2 or shown(px - 1) < 16:
			font_px(host.sentence, px)
			host.sentence.custom_minimum_size.y = ceilf(maxf(2.0 * float(host.f_ui.get_height(shown(SENT_PX))), tall)) + 8.0  # and the gap between lines
			return
		px -= 1


## Shrinks the title until it fits beside the "?" and Menu buttons.
static func fit_title(host, width: float) -> void:
	var text: String = host.title_label.text
	var avail: float = width - HEADER_GAPS - host.help_btn.get_combined_minimum_size().x - host.menu_btn.get_combined_minimum_size().x
	var px := TITLE_PX
	while px > TITLE_MIN_PX and shown(px - 1) >= 16 and host.f_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > avail:
		px -= 1
	font_px(host.title_label, px)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	if label.get_meta(&"_display_px", 0) == px and label.get_theme_font_size(&"font_size") == shown(px):
		return  # called every frame: nothing to lay out again
	label.set_meta(&"_display_px", px)
	label.add_theme_font_size_override(&"font_size", shown(px))


static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
