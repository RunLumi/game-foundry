extends RefCounted
## The play screen fits the window with nothing scrolling. The board is a square: the window's width,
## or, when the height is short, the largest side the rows above and below leave. Spare height goes
## round the header, under the sentence and under the buttons. Under SHORT_PX points high (such as
## 375x600) and with Larger text, spacing shrinks; action buttons never go under 44 px. main.gd
## calls apply().

const Display = preload("res://scripts/kit/display.gd")

const SHORT_PX := 660.0
const HEAD := 0.35  # shares of the spare height: round the title, under the sentence, under the buttons
const SENT := 0.25
const FOOT := 0.4
const TALL := {"sep": 8, "action": 46.0, "top": 8, "bottom": 10}
const SHORT := {"sep": 2, "action": 44.0, "top": 4, "bottom": 6}
const EDGE := 6.0  # the slim edge round the flannel, as board.gd draws it at 375 points
const MIN_UNIT := 56.0  # a square on the small table, the least the page can give (60 when there is room)
const MIN_UNIT_FULL := 36.0  # a square on the full table
const HARD_UNIT := 30.0  # the least square when the screen is full at its shortest (Larger text)
const TITLE_PX := 28
const TITLE_MIN_PX := 18
const SENT_PX := 18
const HEADER_GAPS := 8.0 * 2.0 + 2.0 * 14.0 + 2.0  # between the title, "?" and Menu, and the insets


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX or Display.large_text


## The side the board keeps when the page has room: 56 points a square on the small table, 36 on the full.
static func min_side(n: int) -> float:
	return n * (MIN_UNIT if n <= 5 else MIN_UNIT_FULL) + EDGE * 2.0


## The least side the board can ever take: only when the window is too short for min_side().
static func hard_min(n: int) -> float:
	return n * HARD_UNIT + EDGE * 2.0


## Sets the page's spacing, the action heights, the sentence's two lines, the title size and the
## board's square.
static func apply(host: Node) -> void:
	if host.board == null or host.page == null or host.undo_btn == null or host.scroll == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var k: Dictionary = SHORT if short(view.y) else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	for b in [host.undo_btn, host.mid_btn, host.last_btn, host.play_btn]:
		b.custom_minimum_size.y = k["action"]
	fit_sentence(host, view.x)
	fit_title(host, view.x)
	var header: Control = host.page.get_child(0)
	var sentence_row: Control = host.sentence_row
	header.custom_minimum_size.y = 0.0
	sentence_row.custom_minimum_size.y = 0.0
	var side := board_side(host, view, k)
	host.board.custom_minimum_size = Vector2(side, side)
	var spare := spare_height(host, view, k, side)
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", int(k["bottom"] + spare * FOOT))
	header.custom_minimum_size.y = header.get_combined_minimum_size().y + floorf(spare * HEAD)
	sentence_row.custom_minimum_size.y = sentence_row.get_combined_minimum_size().y + floorf(spare * SENT)


## The sentence has two lines. A longer one is set smaller, never under 16 px as drawn; what still
## does not fit gets a third line.
static func fit_sentence(host, width: float) -> void:
	var room := width - 2.0 * 14.0
	var px := SENT_PX
	while true:
		var tall: float = host.f_ui.get_multiline_string_size(host.sentence.text, HORIZONTAL_ALIGNMENT_LEFT, room, shown(px)).y
		var line: float = host.f_ui.get_height(shown(px))
		if tall <= line * 2.2 or shown(px - 1) < 16:
			font_px(host.sentence, px)
			host.sentence.custom_minimum_size.y = maxf(2.0 * float(host.f_ui.get_height(shown(SENT_PX))), tall) + 4.0
			return
		px -= 1


## Usable width and height of the window for the page (safe-area insets already removed).
static func _usable(host: Node, view: Vector2) -> Vector2:
	return Vector2(view.x + host.scroll.offset_right - host.scroll.offset_left,
		view.y + host.scroll.offset_bottom - host.scroll.offset_top)


## Height of everything on the page except the board, with the separations.
static func _others(host: Node, k: Dictionary) -> float:
	var others: float = float(k["sep"]) * (host.page.get_child_count() - 1)
	# The chooser takes the place of the sentence and the buttons, so the board never moves.
	if not host.chooser.visible:
		var talk: float = maxf(host.sentence_row.get_combined_minimum_size().y, host.sentence.custom_minimum_size.y)
		host.chooser.custom_minimum_size.y = talk + maxf(host.action_row.get_combined_minimum_size().y, k["action"])
	for c in host.page.get_children():
		if c != host.board and (c as Control).visible:
			others += (c as Control).get_combined_minimum_size().y
	return others


## The board's side: the window's width, or what the height leaves after everything else.
static func board_side(host, view: Vector2, k: Dictionary) -> float:
	var use := _usable(host, view)
	var room: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k)
	var n := int(host.st["n"])
	return floorf(clampf(minf(use.x, room), hard_min(n), maxf(hard_min(n), use.x)))


## Height left over when the board has its side.
static func spare_height(host, view: Vector2, k: Dictionary, side: float) -> float:
	var use := _usable(host, view)
	var spare: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k) - side
	return maxf(0.0, spare)


## Shrinks the title (never below TITLE_MIN_PX) until it fits beside the "?" and Menu buttons.
static func fit_title(host, width: float) -> void:
	var text: String = host.title_label.text
	var avail: float = width - HEADER_GAPS - host.help_btn.get_combined_minimum_size().x - host.menu_btn.get_combined_minimum_size().x
	var px := TITLE_PX
	while px > TITLE_MIN_PX and host.f_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, shown(px)).x > avail:
		px -= 1
	font_px(host.title_label, px)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	label.add_theme_font_size_override(&"font_size", shown(px))


## The drawn size of a base size: larger with Larger text.
static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
