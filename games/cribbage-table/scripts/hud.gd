extends RefCounted
## Everything around the cards: the header ("?" and menu), the two score plaques, the count disc
## and the list of counted lines, the status line, and the action row (undo, hint, last hand, the
## main key). Builds once; render() only updates. Changes state only through the host's methods.

const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const Marks = preload("res://scripts/marks.gd")
const PegBoard = preload("res://scripts/board.gd")

const TABLE := Color("#3B2A20")
const ON_TABLE := Color("#F3E6D3")
const MAPLE := Color("#E5BE86")
const MAPLE_DEEP := Color("#B98B52")
const CREAM := Color("#FFFBF2")
const INK := Color("#2A1E17")
const COBALT := Color("#2D5DA8")
const CRANBERRY := Color("#A12F3F")
const GOLD := Color("#E8B04A")
const GOLD_EDGE := Color("#9C6A1C")
const RAISED := Color("#4F392C")
const SHADOW := Color(0, 0, 0, 0.4)
const BUTTON := 52.0  # the round icon buttons: 44 px even on a 320 px wide phone
const TALLY_ROWS := 5
const DIGITS := 28  # the scores
const STATUS_H := 50.0  # two lines, so that the table does not jump
const KEY_REST_MS := 450  # a second tap on the key must not hit what the key has just become

var host = null
var built := false
var title: Label
var help_btn: Button
var menu_btn: Button
var plaques: Array = []  # [{box, name, num}]
var status: Label
var status_large := false
var undo_btn: Button
var hint_btn: Button
var last_btn: Button
var icons: Dictionary = {}
var key_btn: Button
var key_since := -KEY_REST_MS
var tally_rows: Array = []  # [{row, name, pts}]


func _init(h) -> void:
	host = h


## Everything on the page, from top to bottom. The layers over it are made by main.gd.
func build_page() -> void:
	var bg := ColorRect.new()
	bg.color = TABLE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	Look.texture_layer(host, Look.grain(Color("#1A120C"), 0.07, 128, 5))
	host.scroll = ScrollContainer.new()
	host.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.add_child(host.scroll)
	host.margin = MarginContainer.new()
	host.margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.margin.add_theme_constant_override("margin_top", host.PAGE_TOP)
	host.margin.add_theme_constant_override("margin_bottom", host.PAGE_BOTTOM)
	host.scroll.add_child(host.margin)
	host.page = VBoxContainer.new()
	host.page.add_theme_constant_override("separation", host.TableLayout.GAP)
	host.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.margin.add_child(host.page)
	build_header(host.page)
	build_scores(host.page)
	host.board = PegBoard.new()
	host.board.owner_node = host
	host.board.chip_font = host.f_ui_bold
	host.board.custom_minimum_size.y = host.TableLayout.BOARD_H
	host.page.add_child(host.board)
	host.table = Control.new()
	host.table.custom_minimum_size = Vector2(0, host.TableLayout.MIN_H)
	host.table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.table.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the table keeps its sides
	host.page.add_child(host.table)
	build_table(host.table)
	build_status(host.page)
	build_actions(host.page)


func _round_button(kind: String, a11y: String, cb: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = a11y
	b.tooltip_text = a11y
	b.custom_minimum_size = Vector2(BUTTON, BUTTON)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(RAISED, 25, ON_TABLE.darkened(0.35), 2), "hover": Look.box(RAISED.lightened(0.08), 25, ON_TABLE, 2),
		"pressed": Look.box(GOLD, 25, GOLD_EDGE, 2), "disabled": Look.box(Color(0, 0, 0, 0), 25, ON_TABLE.darkened(0.65), 2),
		"focus": Look.focus_ring(GOLD, 25), "ink": ON_TABLE, "ink_disabled": ON_TABLE.darkened(0.5)}, host.f_ui_bold, 20)
	if kind != "":
		icons[kind] = Marks.Icon.new(kind, ON_TABLE)
		b.add_child(icons[kind])
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		cb.call())
	return b


func build_header(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	title = Look.label(row, "Cribbage Table", Look.font("res://fonts/Lora-Variable.ttf", 700), 26, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.accessibility_name = "Cribbage Table"
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help_btn = _round_button("", I18n.t("Help"), func() -> void: host.sheets.open_help())
	help_btn.text = "?"
	# Without fallbacks: a tall script (Burmese) would stretch the round button.
	help_btn.add_theme_font_override("font", Look.font("res://fonts/Lora-Variable.ttf", 700))
	row.add_child(help_btn)
	menu_btn = _round_button("menu", I18n.t("Open menu"), func() -> void: host.sheets.open_menu())
	row.add_child(menu_btn)


func build_scores(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR  # you left, the computer right, as on the table
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	for p in 2:
		var col: Color = COBALT if p == 0 else CRANBERRY
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", Look.box(CREAM, 12, col, 2, SHADOW, 5, Vector2(0, 3), Vector4(8, 3, 10, 3)))
		row.add_child(box)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		box.add_child(line)
		line.add_child(Marks.Peg.new(p))
		var name_l := Look.label(line, host.who(p), host.f_ui_bold, 16, col, HORIZONTAL_ALIGNMENT_LEFT, false)
		_clip(name_l)
		# Digits only, so no fallback fonts: a tall script would double the height.
		var num := Look.label(line, "0", host.f_num, DIGITS, col, HORIZONTAL_ALIGNMENT_RIGHT, false)
		num.size_flags_horizontal = Control.SIZE_SHRINK_END
		plaques.append({"box": box, "name": name_l, "num": num})


## A long name ends in "…" rather than widening its box; the accessibility name keeps all of it.
func _clip(l: Label) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 1
	l.accessibility_name = l.text


func build_table(table: Control) -> void:
	host.crib_spot = Panel.new()  # where the crib will lie
	var spot := Look.box(Color(0, 0, 0, 0.16), 8, ON_TABLE.darkened(0.35), 2)
	(host.crib_spot as Panel).add_theme_stylebox_override("panel", spot)
	(host.crib_spot as Panel).mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(host.crib_spot)
	host.disc = Panel.new()
	(host.disc as Panel).add_theme_stylebox_override("panel", Look.box(MAPLE, 40, MAPLE_DEEP, 2, SHADOW, 5, Vector2(0, 3)))
	(host.disc as Panel).mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(host.disc)
	host.disc_top = Look.label(host.disc, "", host.f_ui_bold, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	_clip(host.disc_top)
	host.disc_num = Look.label(host.disc, "", host.f_num, 40, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	host.disc_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.starter_tag = Look.label(table, I18n.t("Starter"), host.f_ui_bold, 16, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, false)
	host.crib_peg = Marks.Peg.new(0)
	table.add_child(host.crib_peg)
	host.crib_tag = Look.label(table, I18n.t("Crib"), host.f_ui_bold, 16, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, false)
	_clip(host.starter_tag)
	_clip(host.crib_tag)
	host.tally = VBoxContainer.new()
	host.tally.layout_direction = I18n.direction()
	host.tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.tally.add_theme_constant_override("separation", 0)
	table.add_child(host.tally)
	for i in TALLY_ROWS:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.tally.add_child(row)
		var name_l := Look.label(row, "", host.f_ui_bold, 18, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, false)
		_clip(name_l)
		var pts := Look.label(row, "", host.f_num, 22, ON_TABLE, HORIZONTAL_ALIGNMENT_RIGHT, false)
		pts.size_flags_horizontal = Control.SIZE_SHRINK_END
		tally_rows.append({"row": row, "name": name_l, "pts": pts})


func build_status(page: VBoxContainer) -> void:
	status = Look.label(page, "", host.f_ui_bold, 18, ON_TABLE, HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = STATUS_H
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.max_lines_visible = 2
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func build_actions(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = _round_button("undo", I18n.t("Undo"), func() -> void: host.undo())
	hint_btn = _round_button("hint", I18n.t("Hint"), func() -> void: host.hint())
	last_btn = _round_button("last", I18n.t("Last hand"), func() -> void: host.sheets.open_last_hand())
	for b in [undo_btn, hint_btn, last_btn]:
		row.add_child(b)
	key_btn = Button.new()
	key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a second line, never a wider row
	key_btn.custom_minimum_size = Vector2(0, 56)
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(GOLD, 14, GOLD_EDGE, 4), "hover": Look.key(GOLD.lightened(0.08), 14, GOLD_EDGE, 4),
		"pressed": Look.box(GOLD_EDGE, 14, GOLD_EDGE, 1), "disabled": Look.box(RAISED, 14, ON_TABLE.darkened(0.65), 1),
		"focus": Look.focus_ring(ON_TABLE, 14), "ink": INK, "ink_disabled": ON_TABLE.darkened(0.1)}, host.f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - key_since < KEY_REST_MS and not host.instant:
			return
		host.motion.press(key_btn)
		host.act())
	row.add_child(key_btn)
	built = true


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	for p in 2:
		var q: Dictionary = plaques[p]
		var n: int = host.shown_score(p)
		(q["num"] as Label).text = str(n)
		(q["num"] as Label).accessibility_name = "%s: %d" % [host.who(p), n]
	_fit_names()
	host.crib_tag.accessibility_name = whose_crib(host.crib_owner())
	_render_disc()
	_render_tally()
	status.text = host.status_text()
	status.accessibility_name = status.text
	fit_text(status, status.text, 18, status.size.x - 2.0, 2)
	_give_status_room()
	fit_text(title, title.text, 26, title.size.x)
	_enable(undo_btn, "undo", host.can_undo())
	_enable(hint_btn, "hint", host.my_turn())
	_enable(last_btn, "last", host.sheets.can_open_last_hand())
	_render_key()


## The two plaques share the width by what their names need, for a score of three digits. With
## Larger text the names step down toward the 16 px floor, then the digits go back to their normal
## size, before a name is cut.
func _fit_names() -> void:
	if host.scroll.size.x <= 1.0:
		return
	var f := host.f_ui_bold as Font
	var names := plaques.map(func(q: Dictionary) -> Label: return q["name"])
	var needs := func(px: int) -> Array: return names.map(func(l: Label) -> float: return ceilf(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 2.0)
	var base := 16
	var digits := _px(DIGITS)
	while _px(base - 1) >= 16 and _sum(needs.call(_px(base))) > _name_room(digits):
		base -= 1
	if _sum(needs.call(_px(base))) > _name_room(digits):
		digits = DIGITS
	var wide: Array = needs.call(_px(base))
	# Still too long: both give way in proportion and end in "…".
	var share := minf(1.0, _name_room(digits) / _sum(wide))
	for p in 2:
		_set_px(names[p], base)
		(names[p] as Label).custom_minimum_size.x = floorf(wide[p] * share)
		var num := plaques[p]["num"] as Label
		set_screen_px(num, digits)
		num.custom_minimum_size.x = _digits_wide(digits)


func _sum(a: Array) -> float:
	return a[0] + a[1]


func _digits_wide(px: int) -> float:
	return ceilf((host.f_num as Font).get_string_size("121", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)


## The width both names have together: from the window, not from the row, because a row that long
## names have widened would allow itself more. Taken off: gaps, padding and the peg of each plaque.
func _name_room(digits: int) -> float:
	return host.page_width() - 2.0 * host.margin.get_theme_constant("margin_left") - 10.0 - 2.0 * (18.0 + 20.0 + 10.0 + _digits_wide(digits))


## The line has room for two lines of the script in use. It only grows, so the table keeps still.
func _give_status_room() -> void:
	if status.size.x <= 1.0:
		return
	if status_large != Display.large_text:
		status_large = Display.large_text
		status.custom_minimum_size.y = STATUS_H
	var px := status.get_theme_font_size("font_size")
	var need := status.get_theme_font("font").get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_CENTER, status.size.x, px).y
	status.custom_minimum_size.y = maxf(status.custom_minimum_size.y, ceilf(need) + 2.0 * status.get_theme_constant("line_spacing") + 2.0)


func _enable(b: Button, kind: String, on: bool) -> void:
	b.disabled = not on
	(icons[kind] as Marks.Icon).set_lit(on)


static func whose_crib(p: int) -> String:
	return I18n.t("Your crib") if p == 0 else I18n.t("Computer's crib")


static func whose_hand(p: int) -> String:
	return I18n.t("Your hand") if p == 0 else I18n.t("Computer's hand")


func _render_disc() -> void:
	var top := ""
	var num := ""
	if not host.count_steps.is_empty():
		var st: Dictionary = host.count_step()
		top = whose_crib(st["owner"]) if int(st["stage"]) == 2 else whose_hand(st["owner"])
		num = str(host._count_sum(st["owner"], st["stage"]))
	elif host.phase == "discard":
		top = I18n.t("Chosen")
		num = "%d / 2" % host.selected.size()
	elif host.phase == "peg":
		top = I18n.t("Count")
		num = str(host.total)
	else:
		num = "%d–%d" % [host.scores[0], host.scores[1]]
	host.disc_top.text = top
	host.disc_top.accessibility_name = "%s: %s" % [top, num]
	host.disc_num.text = num


## The lines of the hand on the table that have been counted so far.
func _render_tally() -> void:
	var lines: Array = []
	for k in host.count_index:
		if host.count_steps[k]["stage"] == host.count_step()["stage"]:
			lines.append(host.count_steps[k])
	for i in TALLY_ROWS:
		var r: Dictionary = tally_rows[i]
		(r["row"] as Control).visible = i < lines.size()
		if i >= lines.size():
			continue
		(r["name"] as Label).text = lines[i]["label"]
		(r["pts"] as Label).text = "+%d" % lines[i]["pts"] if lines[i]["pts"] > 0 else "0"
		(r["name"] as Label).accessibility_name = "%s: %d" % [lines[i]["label"], lines[i]["pts"]]
		var now: bool = i == lines.size() - 1 and host.phase == "counted"
		for l in [r["name"], r["pts"]]:
			(l as Label).add_theme_color_override("font_color", GOLD if now else ON_TABLE)


func _render_key() -> void:
	var was := key_btn.text
	key_btn.disabled = false
	match host.phase:
		"discard":
			key_btn.text = I18n.t("To the crib")
			key_btn.disabled = host.selected.size() != 2
		"peg":
			key_btn.text = I18n.t("Play")
			key_btn.disabled = host.turn != 0 or host.selected.size() != 1
		"counted":
			key_btn.text = I18n.t("Next count") if host.count_index < host.count_steps.size() else I18n.t("Next deal")
		"finished":
			key_btn.text = I18n.t("New game")
	if key_btn.text != was:
		key_since = Time.get_ticks_msec()
	key_btn.accessibility_name = key_btn.text
	fit_text(key_btn, key_btn.text, 20, key_btn.size.x - 28.0, 2, key_btn.custom_minimum_size.y - 4.0)


## Steps a text down from `base` px, times Larger text, until it fits: whole words, at most
## `lines` lines and `high` px. Never under 16 px on the screen.
static func fit_text(c: Control, text: String, base: int, wide: float, lines: int = 1, high: float = 1000.0) -> void:
	if wide <= 1.0:
		return
	var f := c.get_theme_font("font")
	while _px(base - 1) >= 16 and not _fits(f, text, _px(base), wide, lines, high):
		base -= 1
	_set_px(c, base)


## The size on the screen, worked out exactly as the shared kit does (kit/display.gd): it keeps
## the size before Larger text in the meta and multiplies that whenever it is applied again.
static func _px(base: int) -> int:
	return int(round(base * Display.LARGE_SCALE)) if Display.large_text else base


## A size wanted on the screen itself, whatever the text setting.
static func set_screen_px(c: Control, px: float) -> void:
	_set_px(c, int(round(px / Display.LARGE_SCALE)) if Display.large_text else int(px))


static func _set_px(c: Control, base: int) -> void:
	c.set_meta(&"_display_px", base)
	if c.get_theme_font_size("font_size") != _px(base):
		c.add_theme_font_size_override("font_size", _px(base))


static func _fits(f: Font, text: String, fs: int, wide: float, lines: int, high: float) -> bool:
	if lines == 1:
		return f.get_height(fs) <= high and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= wide
	for word in text.split(" "):
		if f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wide:
			return false
	return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, fs).y <= minf(high, f.get_height(fs) * (lines + 0.2))
