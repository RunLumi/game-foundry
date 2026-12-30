extends RefCounted
## Builds the play page for main.gd (`h`): header, plaques, coach, board, status line and keys.
## Also sizes it. State stays in main.gd.

const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const BoardView = preload("res://scripts/board.gd")
const SheetsView = preload("res://scripts/sheets.gd")
const PlaqueView = preload("res://scripts/plaque.gd")
const Icons = preload("res://scripts/icons.gd")
const Language = preload("res://scripts/language.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Fit = preload("res://scripts/fit.gd")
const Display = preload("res://scripts/kit/display.gd")

const COMPACT_HEIGHT := 740.0
const BOARD_MAX := 560.0
const SIDE_MARGIN := 8.0
## A square never gets smaller than 44 px, whatever else is on the page.
const BOARD_MIN := 352.0
## Header width that is not title: 14 px pads each side, "?" 52, Menu 52, two 8 px gaps, slack 4.
const HEADER_RESERVED := 14.0 * 2.0 + 52.0 + 52.0 + 8.0 * 2.0 + 4.0


static func build(h) -> void:
	h.layout_direction = I18n.direction()
	var bg := ColorRect.new()
	bg.color = P.HAINT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bg)
	Look.texture_layer(h, Look.grain(Color.BLACK, 0.06, 128, 5))
	h.scroll = ScrollContainer.new()
	h.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The page keeps its width: the bar would otherwise take room from the board.
	h.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	h.scroll.resized.connect(func() -> void: Language.relayout_soon(h))
	h.add_child(h.scroll)
	h.margin_box = MarginContainer.new()
	h.margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.margin_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.margin_box.add_theme_constant_override("margin_top", 10)
	h.margin_box.add_theme_constant_override("margin_bottom", 16)
	h.scroll.add_child(h.margin_box)
	h.page = VBoxContainer.new()
	h.page.add_theme_constant_override("separation", 12)
	h.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.margin_box.add_child(h.page)
	build_header(h)
	h.opp_plaque = plaque(h)
	h.coach_box = build_coach(h)
	h.spacer_a = spacer(h)
	h.board_view = BoardView.new()
	h.board_view.build()
	h.board_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	h.board_view.square_pressed.connect(h.tap_square)
	h.page.add_child(h.board_view)
	h.you_plaque = plaque(h)
	h.spacer_b = spacer(h)
	build_status(h)
	build_actions(h)
	h.fx_layer = layer(h)
	h.sheet_layer = layer(h)
	h.sheets = SheetsView.new(h)
	h.sheets.sheet_layer = h.sheet_layer


## Flexible space: two equal spacers share the spare height on tall phones, so the board
## floats mid-screen and the status line and keys sit lower, near the thumbs.
static func spacer(h) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.page.add_child(c)
	return c


static func layer(h) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(c)
	return c


static func pad(h, node: Control, px: int = 14) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", px)
	m.add_theme_constant_override("margin_right", px)
	m.add_child(node)
	h.page.add_child(m)
	return m


static func build_header(h) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	pad(h, head)
	h.title_label = Look.label(head, "Checkers Porch", h.f_display, 30, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT, false)
	h.title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	build_help_button(h, head)
	var menu_b := SheetsView.make_button(head, "", h.open_menu.bind(true), false, Vector2(52, 52), h.f_ui_bold)
	menu_b.name = "MenuButton"
	menu_b.accessibility_name = I18n.t("Menu")
	menu_b.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_b.add_child(Icons.new("menu", P.IVORY))


## The round "?" button between the title and Menu. Same place on every screen.
static func build_help_button(h, parent: Node) -> void:
	var b := Button.new()
	b.name = "HelpButton"
	b.text = "?"
	b.accessibility_name = I18n.t("Help")
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var states := {"normal": Look.key(P.HAINT_DEEP, 26, P.EDGE, 2),
		"hover": Look.key(Color("#2F4C5F"), 26, P.EDGE, 2),
		"pressed": Look.key(Color("#1B2C39"), 26, P.EDGE, 1),
		"disabled": Look.box(P.HAINT, 26, P.EDGE, 1),
		"focus": Look.focus_ring(P.LANTERN, 26), "ink": P.IVORY, "ink_disabled": Color("#9FB0BA")}
	Look.dress(b, states, h.f_ui_bold, 22)
	b.pressed.connect(h.open_help)
	parent.add_child(b)


static func plaque(h) -> PlaqueView:
	var p := PlaqueView.new()
	p.build(h.page, h.f_display, h.f_ui, h.f_ui_bold)
	return p


static func build_coach(h) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 16, P.LANTERN, 2, P.SHADOW, 8, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	h.page.add_child(box)
	var row := HBoxContainer.new()  # beside the text: small phones have no height to spare
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	h.coach_label = Look.label(row, "", h.f_ui, 17, P.IVORY)
	h.coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.coach_label.size_flags_stretch_ratio = 2.4
	var ok := SheetsView.make_button(row, I18n.t("Got it"), h._got_it, true, Vector2(88, 48), h.f_ui_bold)
	ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return box


static func build_status(h) -> void:
	h.status_label = Look.label(null, "", h.f_ui_bold, 18, P.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	h.status_label.text_direction = Control.TEXT_DIRECTION_INHERITED
	pad(h, h.status_label, 14)


static func build_actions(h) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	h.page.add_child(row)
	h.undo_btn = SheetsView.make_button(row, I18n.t("Undo"), h.undo, false, Vector2(0, 52), h.f_ui_bold)
	h.hint_btn = SheetsView.make_button(row, I18n.t("Hint"), h.hint, false, Vector2(0, 52), h.f_ui_bold)
	h.new_btn = SheetsView.make_button(row, I18n.t("New game"), h._on_new_game, false, Vector2(0, 52), h.f_ui_bold)


## The board is as wide as the screen less 8 px a side, but gives height back so that the whole
## page fits; its squares never go under 44 px (then the page scrolls).
static func layout(h) -> void:
	# The height between the notch and the home bar, which the scroll container has.
	var high: float = h.scroll.size.y if h.scroll.size.y > 1.0 else h.get_viewport_rect().size.y
	h.tight = false  # before anything is measured
	var others := _measure(h, high < COMPACT_HEIGHT)
	var least := minf(BOARD_MIN, h.page_wide) + _second_line(h)
	# Larger text and tall scripts need the short form on tall phones too.
	if not h.compact and others + least > high:
		others = _measure(h, true)
	# Burmese on the smallest phone: the opponent's plaque gives way, as it does for the coach.
	if others + least > high and not h.coach_box.visible:
		h.tight = true
		others = _measure(h, true)
	h.board_view.fit(floorf(clampf(high - others, minf(BOARD_MIN, h.page_wide), h.page_wide)))


## What a message of two lines adds to the page later on: the board must not move for it.
static func _second_line(h) -> float:
	var f: Font = h.status_label.get_theme_font("font")
	var words := I18n.t(P.YOUR_MOVE)
	var two := Fit.line_height(f, words, Fit.FLOOR if Display.large_text else 18) * 2.0
	return maxf(0.0, two - Fit.line_height(f, words, Fit.px(18)))


## Lays the page out in the short or the roomy form; returns the height of all but the board.
static func _measure(h, short: bool) -> float:
	h.compact = short
	h.page.add_theme_constant_override("separation", 4 if short else 10)
	h.margin_box.add_theme_constant_override("margin_top", 3 if short else 10)
	h.margin_box.add_theme_constant_override("margin_bottom", 2 if short else 14)
	for b in [h.undo_btn, h.hint_btn, h.new_btn]:
		b.custom_minimum_size.y = 48.0 if short else 52.0
	var wide: float = h.get_viewport_rect().size.x
	var m := maxf(SIDE_MARGIN, (wide - BOARD_MAX) / 2.0)
	h.margin_box.add_theme_constant_override("margin_left", int(m))
	h.margin_box.add_theme_constant_override("margin_right", int(m))
	h.page_wide = wide - 2.0 * m
	fit_title(h, h.page_wide - HEADER_RESERVED)
	h.render()
	return h.margin_box.get_combined_minimum_size().y - h.board_view.custom_minimum_size.y


## Fits the title on one line in `room`: the largest base size from 30 down to 18 whose
## displayed size (x1.25 with Larger text) fits. The base is stored where display.gd reads
## it, so toggling Larger text scales from the fitted size; render() refits after a toggle.
static func fit_title(h, room: float) -> void:
	h.title_room = room
	var k: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var base := 30
	while base > 18 and h.f_display.get_string_size(h.title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(base * k))).x > room:
		base -= 1
	h.title_label.set_meta(&"_display_px", base)
	h.title_label.add_theme_font_size_override("font_size", int(round(base * k)))
