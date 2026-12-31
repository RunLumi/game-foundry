extends RefCounted
## The play page fits every window without scrolling, and the board uses the room it has.
## Under SHORT_PX points high, and with Larger text, spacing, the title and the buttons get
## smaller; no button goes under 44 pt. The board takes the largest square its width allows,
## or what the page has left. The status line reserves two lines in every window, so the
## board never moves when a sentence gets longer. main.gd calls apply().

const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Board = preload("res://scripts/board.gd")

const BIG_DIE := 96.0
const SHORT_PX := 700.0
const STATUS_PX := 18
const TWO_LINES_GAP := 3.0
const TALL := {"sep": 8, "action": 52.0, "die": 68.0, "title": 28, "title_gap": -4, "pad": 12.0, "top": 8, "bottom": 10}
const SHORT := {"sep": 4, "action": 44.0, "die": 56.0, "title": 24, "title_gap": -6, "pad": 9.0, "top": 4, "bottom": 5}


static func short(view_h: float) -> bool:
	return view_h < SHORT_PX


## Sets the page's spacing and the sizes of the play screen for the window's height.
static func apply(host: Node) -> void:
	if host.board == null or host.status == null or host.undo_btn == null or host.title_label == null:
		return  # the page is still being built
	var k: Dictionary = SHORT if short(host.get_viewport_rect().size.y) or Display.large_text else TALL
	host.page.add_theme_constant_override("separation", k["sep"])
	host.status.custom_minimum_size.y = two_lines(host.f_ui_bold)
	for b in [host.undo_btn, host.hint_btn]:
		b.custom_minimum_size.y = k["action"]
		for state in ["normal", "hover", "pressed", "disabled"]:
			var face := b.get_theme_stylebox(state) as StyleBoxFlat
			face.content_margin_left = k["pad"]
			face.content_margin_right = k["pad"]
	_size_tray(host, k["die"])  # measured from the smallest tray, never from the last one
	host.margin.add_theme_constant_override("margin_top", k["top"])
	host.margin.add_theme_constant_override("margin_bottom", k["bottom"])
	# The round "?" is as tall as its font, not its padding, so the header keeps one row.
	for state in ["normal", "hover", "pressed"]:
		var round_face := host.help_btn.get_theme_stylebox(state) as StyleBoxFlat
		round_face.content_margin_top = 0.0
		round_face.content_margin_bottom = 0.0
	var titles: Control = host.title_label.get_parent()
	titles.add_theme_constant_override("separation", k["title_gap"])
	font_px(host.title_label, k["title"])
	_fit_board(host)
	_grow_die(host, k["die"])


## The die grows into height the board cannot use, and the cards with it.
static func _grow_die(host: Node, least: float) -> void:
	var free: float = _room(host) - _others(host) - host.board.custom_minimum_size.y
	var side := floorf(clampf(least + free * 0.4, least, BIG_DIE))
	_size_tray(host, side)


static func _size_tray(host: Node, side: float) -> void:
	host.die_btn.custom_minimum_size = Vector2(side, side)
	for c in host.cards:
		c.custom_minimum_size.y = side


static func _room(host: Node) -> float:
	return host.scroll.size.y - host.margin.get_theme_constant("margin_top") - host.margin.get_theme_constant("margin_bottom")


## The height of everything on the page but the board.
static func _others(host: Node) -> float:
	var sum: float = host.page.get_theme_constant("separation") * (host.page.get_child_count() - 1)
	for c in host.page.get_children():
		if c != host.court:
			sum += (c as Control).get_combined_minimum_size().y
	return sum + host.court.get_theme_constant("separation") + host.status.get_combined_minimum_size().y


## The board is as tall as its width asks for, or as the page has left beside everything else.
static func _fit_board(host: Node) -> void:
	var width: float = host.scroll.size.x - host.margin.get_theme_constant("margin_left") - host.margin.get_theme_constant("margin_right")
	var least := Board.GRID * Board.MIN_CELL
	host.board.custom_minimum_size.y = clampf(_room(host) - _others(host), least, maxf(least, minf(width, Board.GRID * Board.MAX_CELL)))


## Height of two status lines, measured in the current language: Chinese comes from a fallback
## font whose lines are taller than the main font says.
static func two_lines(f: Font) -> float:
	var px := int(round(STATUS_PX * Display.LARGE_SCALE)) if Display.large_text else STATUS_PX
	var line := I18n.t("Tap a token with a halo. Its badge shows what happens.")
	var drawn := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).y
	return ceilf(2.0 * maxf(f.get_height(px), drawn) + TWO_LINES_GAP)


## Sets a label's size in base points. Display scales that base for Larger text.
static func font_px(label: Control, px: int) -> void:
	label.set_meta(&"_display_px", px)
	var shown := int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
	label.add_theme_font_size_override(&"font_size", shown)
