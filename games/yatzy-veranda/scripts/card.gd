extends RefCounted
## The score card: upper faces on the left, lower boxes on the right. Each box is a
## row button of at least 48 px (44 on a short screen) that scores when tapped. Shows the card that main.gd
## owns; it never changes rules.
##
## Preview and scored values never rely on colour alone: a preview is pencil, italic,
## regular weight with a leading "+" ("+10", "+0"); a scored value is bold ink with no
## sign, and a scored 0 carries a short dash underneath.

const Look = preload("res://scripts/kit/skin.gd")
const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Icons = preload("res://scripts/icons.gd")
const Words = preload("res://scripts/words.gd")

const SCORE_COLUMN := 40.0
const DASH_WIDTH := 14.0
const ROW := 48.0
const ROW_TIGHT := 44.0


## The hint's mark on a row: a gold frame edged in ink, with a pointer. It takes no taps.
class Mark extends Control:
	func _draw() -> void:
		for pass_no in 2:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(10)
			ring.set_border_width_all(6 if pass_no == 0 else 3)
			ring.border_color = P.INK if pass_no == 0 else P.SUN
			draw_style_box(ring, Rect2(Vector2.ZERO, size) if pass_no == 0 else Rect2(Vector2.ZERO, size).grow(-1.5))
		Icons.pointer(self, Vector2(size.x * 0.5, size.y - 1.0), 8.0)


## How far the upper boxes are from 63, with a notch where an even pace would be by now.
class Track extends Control:
	var share := 0.0
	var pace := 0.0

	func _draw() -> void:
		var h := size.y
		var bed := StyleBoxFlat.new()
		bed.set_corner_radius_all(int(h * 0.5))
		bed.bg_color = Color("#FAF4E8")
		bed.border_color = Color("#6B625B")
		bed.set_border_width_all(1)
		draw_style_box(bed, Rect2(Vector2.ZERO, size))
		if share > 0.0:
			var fill := StyleBoxFlat.new()
			fill.set_corner_radius_all(int(h * 0.5))
			fill.bg_color = Color("#4E6B4A")
			var w := maxf(h, size.x * minf(share, 1.0))
			draw_style_box(fill, Rect2(Vector2(size.x - w if is_layout_rtl() else 0.0, 0), Vector2(w, h)))
		if pace > 0.0:
			var x := size.x * (1.0 - pace if is_layout_rtl() else pace)
			draw_line(Vector2(x, -3), Vector2(x, h + 3), Color("#2A2522"), 2.0)

var g: Control
var panel: PanelContainer
var style := -1
var rows: Dictionary = {}
var values: Dictionary = {}
var bars: Dictionary = {}
var dashes: Dictionary = {}
var frames: Dictionary = {}
var name_labels: Dictionary = {}
var captions: Array = []
var track: Track
var progress: Label
var bonus_line: Label
var extra_line: Label
var f_ui: Font
var f_ui_bold: Font
var f_num: Font
var f_preview: Font


func _init(owner: Control) -> void:
	g = owner


func build(parent: VBoxContainer, card_style: int) -> void:
	f_ui = g.f_ui
	f_ui_bold = g.f_ui_bold
	f_num = g.f_num
	f_preview = _italic_regular()
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.CARD, 18, Color(0.31, 0.2, 0.1, 0.22), 1,
		P.SHADOW, 10, Vector2(0, 4), Vector4(8, 7, 8, 7)))
	parent.add_child(panel)
	_build_style(card_style)


## Regular weight with a slight slant: the preview face.
func _italic_regular() -> Font:
	var fv := Look.font(P.FONT_UI, 400) as FontVariation
	if fv != null:
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	return fv if fv != null else f_ui


func set_style(card_style: int) -> void:
	if card_style == style:
		return
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	rows.clear()
	values.clear()
	bars.clear()
	dashes.clear()
	frames.clear()
	name_labels.clear()
	captions.clear()
	_build_style(card_style)


func _build_style(card_style: int) -> void:
	style = card_style
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	panel.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 3)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	captions = [Look.label(left, I18n.t("Upper"), f_ui_bold, 16, P.PENCIL), Look.label(right, I18n.t("Lower"), f_ui_bold, 16, P.PENCIL)]
	for b in R.FACES:
		_row(left, b)
	progress = Look.label(left, "", f_ui, 16, P.INK)
	track = Track.new()
	track.custom_minimum_size = Vector2(0, 9)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(track)
	bonus_line = Look.label(left, "", f_ui_bold, 16, P.SAGE)
	var lower: Array = R.CLASSIC_LOWER if style == R.CLASSIC else R.NORDIC_LOWER
	for b in lower:
		_row(right, b)
	extra_line = Look.label(right, "", f_ui_bold, 16, P.SAGE)


func _row(parent: Container, box: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, ROW)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.text = ""
	var ring := Look.focus_ring(P.INK, 10)
	var pad := Vector4(6, 4, 6, 4)
	Look.dress(b, {
		"normal": Look.box(P.CARD, 10, Color(0.31, 0.2, 0.1, 0.16), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(P.CARD_ALT, 10, Color(0.31, 0.2, 0.1, 0.3), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(P.CARD_ALT, 10, P.TERRACOTTA, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(P.LINEN, 10, Color(0.31, 0.2, 0.1, 0.12), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": ring,
		"ink": P.INK,
		"ink_disabled": P.PENCIL,
	})
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	# Wraps only when the column is too narrow (Larger text, long words).
	var name_label := Look.label(h, Words.short(box), f_ui_bold, 16, P.INK)
	name_label.add_theme_constant_override("line_spacing", -5)
	name_labels[box] = name_label
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(SCORE_COLUMN, 0)
	column.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(column)
	var value := Look.label(column, "", f_num, 20, P.PENCIL, HORIZONTAL_ALIGNMENT_RIGHT, false)
	value.clip_text = true
	var dash := ColorRect.new()
	dash.color = P.INK
	dash.custom_minimum_size = Vector2(DASH_WIDTH, 2)
	dash.size_flags_horizontal = Control.SIZE_SHRINK_END
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.visible = false
	column.add_child(dash)
	var bar := ColorRect.new()
	bar.color = P.TERRACOTTA
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.visible = false
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -3
	b.add_child(bar)
	var frame := Mark.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.visible = false
	b.add_child(frame)
	frames[box] = frame
	b.pressed.connect(g._on_box.bind(box))
	parent.add_child(b)
	rows[box] = b
	values[box] = value
	bars[box] = bar
	dashes[box] = dash


func row(box: String) -> Button:
	return rows.get(box)


## Draws the card for `card`. `live` means the player may score now with `dice`.
func render(card: Dictionary, dice: Array, live: bool, tight: bool = false) -> void:
	if rows.is_empty():
		return
	for c in captions:
		c.visible = not tight
	var legal: Array = R.legal_boxes(style, dice, card) if live else []
	var best := _best(card, dice, legal)
	for box in rows:
		_render_row(String(box), card, dice, legal, best, live)
		frames[box].visible = live and g.advises_box() and String(g.advice["box"]) == box
		if frames[box].visible:
			rows[box].accessibility_name += ", " + I18n.t("the hint takes this one")
		_fit_row(box, tight)
	_render_summary(card)


## A row is as tall as its name needs, never less than a finger.
func _fit_row(box: String, tight: bool) -> void:
	var l: Label = name_labels[box]
	var room: float = (g.screen.room() - 16.0 - 8.0) * 0.5 - 16.0 - SCORE_COLUMN - 4.0
	var px := l.get_theme_font_size("font_size")
	var tall := f_ui_bold.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, room, px).y
	rows[box].custom_minimum_size.y = maxf(ROW_TIGHT if tight else ROW, tall + 4.0)


## The box that gives the most points with these dice, or "" when every open box gives zero.
func most_points(card: Dictionary, dice: Array) -> String:
	return _best(card, dice, R.legal_boxes(style, dice, card))


## Brings a row into view on a small screen.
func show_row(box: String) -> void:
	if rows.has(box):
		g.scroll.ensure_control_visible(rows[box])


## The moment a score is written: its number pops when the row is on screen.
func celebrate_row(box: String, on_screen: bool) -> void:
	if on_screen and rows.has(box) and g.cards[g.view_player()].has(box):
		g.motion.pop(rows[box], 0.6)


func _best(card: Dictionary, dice: Array, legal: Array) -> String:
	var pick := ""
	var top := 0
	for b in legal:
		var gain := R.gain(style, String(b), dice, card)
		if gain > top:
			top = gain
			pick = String(b)
	return pick


## Scored: bold ink, no sign (a scored 0 also gets a dash underneath).
func _show_scored(value: Label, dash: ColorRect, points: int) -> void:
	value.text = str(points)
	value.add_theme_font_override("font", f_num)
	value.add_theme_color_override("font_color", P.INK)
	dash.visible = points == 0


## Preview: pencil, italic, regular weight, with a leading "+".
func _show_preview(value: Label, dash: ColorRect, points: int) -> void:
	value.text = "+%d" % points
	value.add_theme_font_override("font", f_preview)
	value.add_theme_color_override("font_color", P.PENCIL)
	dash.visible = false


func _render_row(box: String, card: Dictionary, dice: Array, legal: Array, best: String, live: bool) -> void:
	var btn: Button = rows[box]
	var value: Label = values[box]
	var bar: ColorRect = bars[box]
	var dash: ColorRect = dashes[box]
	var label := Words.box(box)
	bar.visible = false
	dash.visible = false
	btn.disabled = false
	if card.has(box):
		_show_scored(value, dash, int(card[box]))
		btn.accessibility_name = "%s: %s" % [label, I18n.t("scored %d") % int(card[box])]
		return
	if dice.size() != 5:
		value.text = ""
		btn.accessibility_name = "%s: %s" % [label, I18n.t("open")]
		btn.disabled = not live
		return
	if legal.has(box):
		var gain := R.gain(style, box, dice, card)
		_show_preview(value, dash, gain)
		btn.accessibility_name = "%s: %s" % [label, I18n.t("gives %d now") % gain]
		bar.visible = box == best and gain > 0
		btn.disabled = not live
		return
	value.text = ""
	btn.disabled = true
	btn.accessibility_name = "%s: %s" % [label, I18n.t("not allowed now")]


func _render_summary(card: Dictionary) -> void:
	var up := R.upper_sum(card)
	var target: int = R.UPPER_TARGET
	var amount: int = R.UPPER_BONUS[style]
	progress.text = I18n.t("Upper: %d of %d") % [up, target]
	var ahead := R.upper_pace(card)
	track.share = float(up) / target
	track.pace = 0.0 if up >= target or up == 0 and ahead == 0 else float(up - ahead) / target
	track.queue_redraw()
	if R.upper_bonus(style, card) > 0:
		bonus_line.text = I18n.t("Bonus +%d earned") % amount
	elif up + R.upper_room(card) < target:
		bonus_line.text = I18n.t("No bonus this time")
	elif ahead > 0:
		bonus_line.text = I18n.t("Bonus +%d: %d ahead") % [amount, ahead]
	elif ahead < 0:
		bonus_line.text = I18n.t("Bonus +%d: %d behind") % [amount, -ahead]
	else:
		bonus_line.text = I18n.t("Bonus +%d: on pace") % amount
	var n := int(card.get(R.EXTRA, 0)) if style == R.CLASSIC else 0
	extra_line.text = I18n.t("Extra Yatzy: +%d") % (R.EXTRA_BONUS * n) if n > 0 else ""
	extra_line.visible = n > 0
