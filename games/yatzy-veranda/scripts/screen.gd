extends RefCounted
## Builds and draws the play screen: header, plates with the vine, tray, keys, status line, coach
## and score card. main.gd (`g`) owns the state; this file only shows it.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Icons = preload("res://scripts/icons.gd")
const Vine = preload("res://scripts/vine.gd")
const Tray = preload("res://scripts/tray.gd")
const CardView = preload("res://scripts/card.gd")
const Sheets = preload("res://scripts/sheets.gd")

const SIGNATURE_S := 2.8
const EDGE := 16.0

var g: Control
var subtitle: Label
var plate_box: Array = []
var plate_name: Array = []
var plate_total: Array = []
var plate_state: Array = []
var plate_vine: Vine
var coach_label: Label
var margins: MarginContainer
var _vine_key := ""
var _kind := ""  # language, size, mode and so on of the screen as drawn
var _measure_in := 0
var _tight_kind := ""  # the last kind that had to close up


func _init(owner: Control) -> void:
	g = owner


func build() -> void:
	g.layout_direction = I18n.direction()
	var bg := ColorRect.new()
	bg.color = P.LINEN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(bg)
	Look.texture_layer(g, Look.grain(P.GRAIN, 0.06, 128, 11))
	g.scroll = ScrollContainer.new()
	g.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.add_child(g.scroll)
	margins = MarginContainer.new()
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margins.add_theme_constant_override("margin_left", int(EDGE))
	margins.add_theme_constant_override("margin_right", int(EDGE))
	margins.add_theme_constant_override("margin_top", 6)
	margins.add_theme_constant_override("margin_bottom", 8)
	g.scroll.add_child(margins)
	g.page = VBoxContainer.new()
	g.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margins.add_child(g.page)
	g.fx_layer = _layer()
	g.sheet_layer = _layer()
	_header()
	_plates()
	g.tray = Tray.new(g)
	g.tray.build(g.page)
	_keys()
	_coach()
	g.card_view = CardView.new(g)
	g.card_view.build(g.page, g.style)
	g.sheets = Sheets.new(g)
	g.sheets.sheet_layer = g.sheet_layer


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(c)
	return c


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _header() -> void:
	var head := _row(g.page)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	g.title_label = Look.label(titles, "Yatzy Veranda", g.f_mark, 30, P.TERRACOTTA, HORIZONTAL_ALIGNMENT_LEFT, false)
	g.title_label.accessibility_name = "Yatzy Veranda"
	subtitle = Look.label(titles, "", g.f_ui, 16, P.INK)
	g.help_button = Sheets.make_button("?", g.open_help, "plain", false, 24)
	g.help_button.name = "HelpButton"
	g.help_button.add_theme_font_override("font", g.f_mark)  # Latin only: no other script changes its height
	g.help_button.accessibility_name = I18n.t("Help")
	g.help_button.custom_minimum_size = Vector2(52, 52)
	g.menu_button = Sheets.make_button(I18n.t("Menu"), g._open_menu, "plain", false, 18)
	g.menu_button.custom_minimum_size = Vector2(84, 52)
	for b: Button in [g.help_button, g.menu_button]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		head.add_child(b)


func _plates() -> void:
	var row := _row(g.page)
	for i in 2:
		var plate := PanelContainer.new()
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(plate)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		plate.add_child(h)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = 0.72
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(v)
		plate_name.append(Look.label(v, "", g.f_ui_bold, 17, P.INK))
		plate_total.append(Look.label(v, "0", g.f_num, 28, P.INK, HORIZONTAL_ALIGNMENT_LEFT, false))
		plate_state.append(Look.label(v, "", g.f_ui, 16, P.PENCIL))
		plate_box.append(plate)
		if i == 0:
			plate_vine = Vine.new()
			plate_vine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(plate_vine)


func _keys() -> void:
	var row := _row(g.page)
	g.roll_key = Sheets.make_button(I18n.t("Roll"), g._on_roll_key, "primary", false, 22)
	row.add_child(g.roll_key)
	g.hint_key = Sheets.make_button("", g._on_hint, "plain", false, 18)
	g.hint_key.accessibility_name = I18n.t("Hint")
	Icons.on(g.hint_key, "bulb", P.INK, P.SUN)
	g.undo_key = Sheets.make_button("", g._on_undo, "plain", false, 18)
	g.undo_key.accessibility_name = I18n.t("Undo last score")
	Icons.on(g.undo_key, "undo", P.INK, P.SUN)
	for b: Button in [g.hint_key, g.undo_key]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.add_child(b)
	g.readout = Look.label(g.page, "", g.f_ui_bold, 17, P.INK)
	g.readout.custom_minimum_size = Vector2(0, 24)


func _coach() -> void:
	g.coach_card = PanelContainer.new()
	g.coach_card.add_theme_stylebox_override("panel", Look.box(P.CARD_ALT, 14, P.TERRACOTTA, 2,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	g.page.add_child(g.coach_card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	g.coach_card.add_child(h)
	coach_label = Look.label(h, "", g.f_ui_bold, 17, P.INK)
	coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ok := Sheets.make_button(I18n.t("Got it"), g._got_it, "plain", false, 17)
	ok.custom_minimum_size = Vector2(96, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(ok)


# ── render ──────────────────────────────────────────────────────────────────
## Draws the screen with room to breathe. Where that would scroll (a short phone, a tall script),
## plates and rows close up.
func render() -> void:
	_kind = "%s|%s|%d|%d|%s|%s" % [TranslationServer.get_locale(), g.scroll.size, g.mode, g.style, g.coach < g.COACH_DONE, Display.large_text]
	_render(_kind == _tight_kind)
	_measure_in = 0 if _kind == _tight_kind else 2


## Every frame, from main.gd. Wrapped lines know their height only after a layout, so the page is
## measured two frames after it was drawn.
func tick() -> void:
	if _measure_in == 0:
		return
	_measure_in -= 1
	if _measure_in == 0 and g.page.get_combined_minimum_size().y + 14.0 > g.scroll.size.y:
		_tight_kind = _kind
		_render(true)


func _render(tight: bool) -> void:
	g.page.add_theme_constant_override("separation", 4 if tight else 8)
	margins.add_theme_constant_override("margin_top", 3 if tight else 6)
	margins.add_theme_constant_override("margin_bottom", 3 if tight else 8)
	subtitle.text = heading()
	subtitle.visible = not tight or g.day >= 0 or g.replay
	_render_plates(tight)
	var shown: Array = g.dice if not g.dice.is_empty() else g.last_dice
	g.tray.render(shown, g.held, g.is_live(), g.dice.is_empty())
	var view: int = g.view_player()
	var previews: Array = g.dice if g.is_live() else []
	g.card_view.set_style(g.style)
	g.card_view.render(g.cards[view], previews, g.is_live(), tight)
	_render_keys(tight)
	g.readout.text = Words.status(g)
	g.coach_card.visible = g.coach < g.COACH_DONE and not g.is_over()
	if g.coach_card.visible:
		coach_label.text = I18n.t(P.COACH[g.coach])
	_fit_title()


func heading() -> String:
	if g.day >= 0:
		return I18n.t("Dice of the day")
	if g.replay:
		return I18n.t("Same dice again")
	return "%s · %s" % [I18n.t(P.MODE_NAMES[g.mode]), I18n.t(P.STYLE_NAMES[g.style])]


func _render_plates(tight: bool) -> void:
	for i in 2:
		plate_box[i].visible = i < g.nplayers()
		if not plate_box[i].visible:
			continue
		var active: bool = g.turn == i and not g.is_over()
		plate_name[i].text = g.name_of(i)
		plate_name[i].visible = not tight or g.nplayers() == 2
		plate_total[i].text = str(g.total_of(i))
		plate_state[i].text = _plate_state(i, active)
		plate_state[i].visible = not tight or g.nplayers() == 1
		plate_box[i].accessibility_name = "%s, %d. %s" % [plate_name[i].text, g.total_of(i), plate_state[i].text]
		var pad := Vector4(12, 3, 12, 3) if tight else Vector4(12, 6, 12, 7)
		plate_box[i].add_theme_stylebox_override("panel", Look.box(P.CARD, 14,
			P.TERRACOTTA if active else Color(0.31, 0.2, 0.1, 0.16), 2 if active else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad))
	plate_vine.visible = g.nplayers() == 1
	plate_vine.custom_minimum_size.y = 48.0 if tight else 72.0
	var key := "%d|%s" % [g.games, g.results]
	if key != _vine_key:
		var grown := _vine_key != ""
		_vine_key = key
		plate_vine.setup(g.results, g.games, grown and not g.reduced_motion and not g.is_instant(), vine_words())


func vine_words() -> String:
	return I18n.t("The vine. Games finished: %d") % g.games


func _plate_state(i: int, active: bool) -> String:
	if g.is_over():
		return I18n.t("Final")
	if g.mode == P.MODE_SOLO:
		if g.replay and g.before >= 0:
			return I18n.t("Last time: %d") % g.before
		var b := int(g.best[g.style])
		return I18n.t("Best: %d") % b if b > 0 else I18n.t("First game")
	if not active:
		return I18n.t("Waiting")
	if i == 1 and g.mode == P.MODE_MAREN:
		return I18n.t("Playing")
	return I18n.t("Your turn") if g.mode == P.MODE_MAREN else I18n.t("To play")


func _render_keys(tight: bool) -> void:
	var over: bool = g.is_over()
	var done: bool = not g.dice.is_empty() and (g.rolls >= 3 or g.held == 31)
	g.roll_key.disabled = not over and (g.maren_on or done)
	if over:
		g.roll_key.text = I18n.t("See result")
	elif g.maren_on:
		g.roll_key.text = I18n.t("Maren is playing")
	elif g.dice.is_empty():
		g.roll_key.text = I18n.t("Roll")
	elif done:
		g.roll_key.text = I18n.t("Choose a box")
	else:
		g.roll_key.text = I18n.t("Roll %d of 3") % (g.rolls + 1)
	g.undo_key.disabled = g.undo.is_empty()
	g.hint_key.disabled = not g.is_live()
	var tall := 50.0 if tight else 58.0
	g.roll_key.custom_minimum_size = Vector2(0, tall)
	for b: Button in [g.hint_key, g.undo_key]:
		b.custom_minimum_size = Vector2(62, tall)
		(b.get_child(0) as Control).modulate.a = 0.35 if b.disabled else 1.0
	_fit_key()


## The width the page may use: the screen less the safe area, margins and a scroll bar. Not the page's own
## size, which a too wide row would already have stretched.
func room() -> float:
	var bar: float = g.scroll.get_v_scroll_bar().get_combined_minimum_size().x
	return g.get_viewport_rect().size.x - g.scroll.offset_left + g.scroll.offset_right - EDGE * 2.0 - bar


func _px(base: int) -> int:
	return roundi(base * Display.LARGE_SCALE) if Display.large_text else base


## Largest size from `base` down to `least` whose text fits `width` on one line.
func _fit(c: Control, font: Font, text: String, base: int, least: int, width: float) -> void:
	var px := base
	while px > least and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(px)).x > width:
		px -= 1
	c.set_meta(&"_display_px", px)
	c.add_theme_font_size_override("font_size", _px(px))


func _fit_key() -> void:
	_fit(g.roll_key, g.roll_key.get_theme_font("font"), g.roll_key.text, 22, 16, room() - 62 * 2 - 16 - 30)


func _fit_title() -> void:
	# Measured from the text: the button itself takes a new text size only a frame later.
	var menu: float = g.menu_button.get_theme_font("font").get_string_size(g.menu_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(18)).x
	var width := room() - 16.0 - 52.0 - maxf(84.0, menu + 26.0)
	_fit(g.title_label, g.f_mark, g.title_label.text, 30, 16, width - 2.0)


# ── moments ─────────────────────────────────────────────────────────────────
func count_up(i: int, to: int) -> void:
	if g.reduced_motion or not g.is_inside_tree():
		return
	var label: Label = plate_total[i]  # the tween ends with its label
	label.create_tween().tween_method(func(v: float) -> void: label.text = str(int(v)), 0.0, float(to), 0.6)


## Yatzy: the dice line up and a sun banner rises over the tray.
func signature() -> void:
	g.tray.line_up()
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", Look.box(P.SUN, 18, P.SUN_DEEP, 3, P.SHADOW, 12,
		Vector2(0, 4), Vector4(22, 8, 22, 8)))
	Look.label(banner, "%s · 50" % I18n.t("Yatzy").to_upper(), g.f_display, 30, P.INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	g.fx_layer.add_child(banner)
	_place_banner.call_deferred(banner)
	g.motion.celebrate(g.fx_layer, g.tray.panel.get_global_rect().get_center(), [P.SUN, P.TERRACOTTA, P.SAGE, P.IVORY])
	g.get_tree().create_timer(SIGNATURE_S).timeout.connect(func() -> void:
		if is_instance_valid(banner):
			banner.queue_free())


func _place_banner(banner: Control) -> void:
	if not is_instance_valid(banner) or not g.is_inside_tree():
		return
	banner.global_position = g.tray.panel.get_global_rect().get_center() - banner.size / 2.0
	banner.pivot_offset = banner.size / 2.0
	if g.reduced_motion:
		return
	banner.modulate.a = 0.0
	banner.scale = Vector2(0.6, 0.6)
	var tw: Tween = banner.create_tween().set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.35)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
