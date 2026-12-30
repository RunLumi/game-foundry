extends RefCounted
## The play screen fits the window with nothing scrolling. The board is as wide as the window,
## or, when the height is short, as tall as the rows above and below leave room for. Spare height goes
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
const Board = preload("res://scripts/board.gd")
const MIN_UNIT := 46.0  # the least side of a floor square when the page has room
const HARD_UNIT := 40.0  # the least when the screen is at its shortest (Larger text)
const STAVE := {false: 74.0, true: 58.0}  # the strip of music, tall and short
const MAX_UNIT := 120.0
const TITLE_PX := 28
const TITLE_MIN_PX := 14  # with Larger text this is drawn at 17 or 18; see fit_title
const SENT_PX := 18
const HEADER_GAPS := 8.0 * 2.0 + 2.0 * 14.0 + 2.0  # between the title, "?" and Menu, and the insets


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX or Display.large_text


## Sets the page's spacing, the action heights, the sentence's two lines, the title size and the
## board's size.
static func apply(host: Node) -> void:
	if host.board == null or host.page == null or host.undo_btn == null or host.room.is_empty() or host.scroll == null:
		return  # the page is still being built
	var view: Vector2 = host.get_viewport_rect().size
	var k: Dictionary = SHORT if short(view.y) else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	for b in [host.undo_btn, host.hint_btn, host.next_btn]:
		b.custom_minimum_size.y = k["action"]
	host.stave.custom_minimum_size.y = STAVE[short(view.y)]
	fit_sentence(host, view.x)
	fit_title(host, view.x)
	var header: Control = host.page.get_child(0)
	var sentence_row: Control = host.sentence_row
	header.custom_minimum_size.y = 0.0
	sentence_row.custom_minimum_size.y = 0.0
	var wide := board_width(host, view, k)
	var tall := ceilf(Board.height_for(wide, host.room))
	host.board.custom_minimum_size = Vector2(wide, tall)
	var spare := spare_height(host, view, k, tall)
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
	for c in host.page.get_children():
		if c != host.board and (c as Control).visible:
			others += (c as Control).get_combined_minimum_size().y
	return others


## The board's width: the window's, or what the height leaves after everything else.
static func board_width(host, view: Vector2, k: Dictionary) -> float:
	var use := _usable(host, view)
	var room: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k)
	var least := Board.width_of(HARD_UNIT, host.room)
	var most := minf(use.x, Board.width_of(MAX_UNIT, host.room))
	return floorf(clampf(minf(most, room / Board.height_for(1.0, host.room)), least, maxf(least, most)))


## Height left over when the board has its size.
static func spare_height(host, view: Vector2, k: Dictionary, tall: float) -> float:
	var use := _usable(host, view)
	var spare: float = use.y - float(k["top"]) - float(k["bottom"]) - _others(host, k) - tall
	return maxf(0.0, spare)


## Shrinks the title (never below TITLE_MIN_PX) until it fits beside the "?" and Menu buttons.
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


## The drawn size of a base size: larger with Larger text.
static func shown(px: int) -> int:
	return int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
