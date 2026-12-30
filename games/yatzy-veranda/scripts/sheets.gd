extends RefCounted
## Sheets for Yatzy Veranda: the menu (dice of the day, new game, records, settings), the language
## list, the count of all dice, "?" help, the zero question and the result card. Reads and
## writes game state through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Daily = preload("res://scripts/daily.gd")
const Vine = preload("res://scripts/vine.gd")
const TallyView = preload("res://scripts/tally_view.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")

const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/yatzy-veranda/"
const LINE := Color(0.31, 0.2, 0.1, 0.3)
const CLEAR := Color(0, 0, 0, 0)

## The face of every key; main.gd sets it with the language. Without it a key would use the
## engine's own font, which an iPhone leaves blank in many scripts.
static var face: Font = null

var g: Control
var sheet_layer: Control
var page := ""  # "menu", "language", "dice", "help", "zero", "result", or "" when none is open
var par_label: Label = null
var open_url: Callable = OS.shell_open  # tests replace it
var _return_focus: Control = null
var _scroll: ScrollContainer = null


## Seven days ending today: a drawn die with a tick for each day played, an outline for the rest,
## today underlined. No count of days in a row.
class WeekRow extends Control:
	var marks: Array = []

	func _draw() -> void:
		var side := 24.0
		var gap := 12.0
		var x0 := (size.x - marks.size() * side - (marks.size() - 1) * gap) * 0.5
		for i in marks.size():
			var r := Rect2(x0 + i * (side + gap), 1, side, side)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.bg_color = P.IVORY if marks[i] else CLEAR
			sb.border_color = P.INK if marks[i] else P.PENCIL
			sb.set_border_width_all(2)
			draw_style_box(sb, r)
			if marks[i]:
				var c := r.get_center()
				draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4.5)]), P.TERRACOTTA, 3.0, true)
			if i == marks.size() - 1:
				draw_line(Vector2(r.position.x, r.end.y + 5), Vector2(r.end.x, r.end.y + 5), P.TERRACOTTA, 3.0)


func _init(owner: Control) -> void:
	g = owner


## A tappable key. kind: "primary" (filled terracotta) or "plain"; `selected` marks the chosen
## one of several. Long text takes a second line.
static func make_button(text: String, cb: Callable, kind: String = "plain", selected: bool = false, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	var pad := Vector4(12, 8, 12, 8)
	var states := {"focus": Look.focus_ring(P.INK, 14), "ink": P.INK, "ink_disabled": P.PENCIL}
	if kind == "primary":
		var lip := P.TERRA_DEEP.darkened(0.3)
		states.merge({"normal": Look.key(P.TERRA_DEEP, 14, lip, 3), "hover": Look.key(P.TERRA_DEEP.lightened(0.08), 14, lip, 3),
			"pressed": Look.box(P.TERRA_DEEP.darkened(0.15), 14, lip, 1, CLEAR, 0, Vector2.ZERO, pad),
			"disabled": Look.box(P.CARD_ALT, 14, LINE, 1, CLEAR, 0, Vector2.ZERO, pad)})
		states["ink"] = P.WHITE
	else:
		var fill := P.CARD_ALT if selected else P.CARD
		var edge := P.TERRACOTTA if selected else LINE
		var width := 3 if selected else 1
		states.merge({"normal": Look.box(fill, 14, edge, width, CLEAR, 0, Vector2.ZERO, pad),
			"hover": Look.box(P.CARD_ALT, 14, edge, width, CLEAR, 0, Vector2.ZERO, pad),
			"pressed": Look.box(P.CARD_ALT.darkened(0.06), 14, P.TERRACOTTA, maxi(2, width), CLEAR, 0, Vector2.ZERO, pad),
			"disabled": Look.box(P.LINEN, 14, Color(LINE, 0.15), 1, CLEAR, 0, Vector2.ZERO, pad)})
	Look.dress(b, states, face, size)
	b.pressed.connect(cb)
	return b


# ── sheet frame ─────────────────────────────────────────────────────────────
func is_open() -> bool:
	return page != ""


func close_all() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if page == "language":
		g.font_fallbacks()  # the list borrowed fonts for every script
	page = ""
	par_label = null
	_scroll = null
	var back_to := _return_focus
	_return_focus = null
	if back_to != null and is_instance_valid(back_to) and back_to.is_visible_in_tree():
		back_to.grab_focus()


## Android's Back: the language list and the dice count return to the menu, others close.
func back() -> void:
	if page in ["language", "dice"]:
		open_menu(false)
	else:
		close_all()


func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()


## `frac` > 0 makes a bottom sheet with a scrolling body of that share of the screen; 0 a card in
## the middle. Returns [body, foot].
func _sheet(name: String, frac: float, animate: bool = true) -> Array:
	_return_focus = null
	close_all()
	page = name
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.05, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.LINEN, 20, P.TRAY_EDGE, 2, P.SHADOW, 24,
		Vector2(0, 8), Vector4(16, 16, 16, 16)))
	sheet_layer.add_child(panel)
	var view: Vector2 = g.get_viewport_rect().size
	var width := minf(view.x - 20.0, 560.0)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.anchor_top = 1.0 if frac > 0.0 else 0.5
	panel.anchor_bottom = panel.anchor_top
	panel.offset_top = -10.0 if frac > 0.0 else 0.0
	panel.offset_bottom = panel.offset_top
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if frac > 0.0 else Control.GROW_DIRECTION_BOTH
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	panel.add_child(foot)
	var body := foot
	if frac > 0.0:
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size = Vector2(0, minf(view.y * frac, 640.0))
		foot.add_child(_scroll)
		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 10)
		var clear_of_bar := MarginContainer.new()
		clear_of_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear_of_bar.add_theme_constant_override("margin_left" if g.is_layout_rtl() else "margin_right", 14)
		_scroll.add_child(clear_of_bar)
		clear_of_bar.add_child(body)
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return [body, foot]


func _button(v: Control, text: String, cb: Callable, kind: String = "plain", selected: bool = false, size: int = 18) -> Button:
	var b := make_button(text, cb, kind, selected, size)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	return b


func _caps(v: Control, text: String) -> void:
	var l := Look.label(v, text, g.f_ui_bold, 16, P.PENCIL)
	l.uppercase = true


func _text(v: Control, text: String, bold: bool = false) -> Label:
	return Look.label(v, text, g.f_ui_bold if bold else g.f_ui, 17, P.INK)


func _center(v: Control, text: String, font: Font, size: int, color: Color = P.INK) -> Label:
	return Look.label(v, text, font, size, color, HORIZONTAL_ALIGNMENT_CENTER)


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(animate: bool = true) -> void:
	var parts := _sheet("menu", 0.74, animate)
	var v: VBoxContainer = parts[0]
	_return_focus = g.menu_button
	_daily_block(v)
	_new_game_block(v)
	_caps(v, I18n.t("Records"))
	v.add_child(_vine(96.0, false))
	_text(v, I18n.t("Games finished: %d") % g.games, true)
	_text(v, "%s · %s" % [I18n.t("Best Classic: %d") % int(g.best[0]), I18n.t("Best Nordic: %d") % int(g.best[1])])
	_text(v, I18n.t("Against Maren: %d won, %d lost") % [g.wins, g.losses])
	_button(v, I18n.t("Are the dice fair?"), open_dice).name = "DiceButton"
	_caps(v, I18n.t("Settings"))
	v.add_child(_switch("ReduceMotionToggle", I18n.t("Reduce motion"), g.reduced_motion, g.set_reduced_motion))
	Feedback.attach_toggles(g)
	_localize_kit(v)
	_button(v, I18n.t("Language: %s") % _language_name(g.lang), open_language).name = "LanguageRow"
	_button(v, I18n.t("Show the tips again"), g.replay_tips)
	Look.label(v, I18n.t(P.FOOTER), g.f_ui, 16, P.PENCIL)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(parts[1], I18n.t("Close"), close_all)


## Redraws the menu after a choice and stays at the same place in it.
func refresh_menu() -> void:
	var at := _scroll.scroll_vertical if page == "menu" and _scroll != null else 0
	var focused := g.get_viewport().gui_get_focus_owner()
	var key: String = focused.name if focused != null and sheet_layer.is_ancestor_of(focused) else ""
	open_menu(false)
	(func() -> void:
		if page != "menu" or not is_instance_valid(_scroll):
			return
		var again := sheet_layer.find_child(key, true, false) as Control if key != "" else null
		if again != null:
			again.grab_focus()
		_scroll.scroll_vertical = at).call_deferred()


func _daily_block(v: VBoxContainer) -> void:
	if g.day >= 0:
		_button(v, I18n.t("Back to your own game"), func() -> void:
			close_all()
			g.leave_daily(), "primary", false, 20).name = "LeaveDailyButton"
	var done: bool = g.daily_done.has(g.today())
	# An unfinished game with older dice of the day is finished or left first, never dropped here.
	if g.day < 0 or g.is_over():
		_button(v, I18n.t("Dice of the day: played") if done else I18n.t("Dice of the day"), func() -> void:
			close_all()
			g.play_daily(), "plain" if done or g.day >= 0 else "primary", false, 20).name = "DailyButton"
	_week_row(v)


func _week_row(v: VBoxContainer) -> void:
	var row := WeekRow.new()
	row.name = "WeekRow"
	row.marks = Daily.week(g.daily_done, g.today())
	row.custom_minimum_size = Vector2(0, 34)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = I18n.t("Dice of the day, last seven days: %d played") % row.marks.count(true)
	v.add_child(row)


func _new_game_block(v: VBoxContainer) -> void:
	_caps(v, I18n.t("New game"))
	for m in 3:
		_choice(v, I18n.t(P.MODE_NAMES[m]), g.set_pending_mode.bind(m), g.pending_mode == m).name = "Mode%d" % m
	if g.pending_mode == P.MODE_MAREN:
		v.add_child(_switch("SameDiceToggle", I18n.t("Same dice for both"), g.same_dice, g.set_same_dice))
	if g.pending_mode == P.MODE_PASS and g.mode == P.MODE_PASS:
		for i in 2:
			_name_field(v, i)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for s in 2:
		var b := _choice(row, "%s · %d" % [I18n.t(P.STYLE_NAMES[s]), R.boxes(s).size()], g.set_pending_style.bind(s), g.pending_style == s)
		b.name = "Style%d" % s
		b.accessibility_description = I18n.t("Boxes on the card: %d") % R.boxes(s).size()
	if g.confirm_new:
		_text(v, I18n.t("This ends the game you are playing."), true)
	_button(v, I18n.t("Yes, start a new game") if g.confirm_new else I18n.t("Start"), g.start_pending,
		"primary", false, 20).name = "StartButton"


func _choice(parent: Control, text: String, cb: Callable, chosen: bool) -> Button:
	var b := _button(parent, text, cb, "plain", chosen, 17)
	if chosen:
		b.accessibility_name = I18n.t("%s, chosen") % text
	return b


func _name_field(v: Control, i: int) -> void:
	var le := LineEdit.new()
	le.text = g.name_of(i)
	le.max_length = P.MAX_NAME
	le.custom_minimum_size = Vector2(0, 48)
	le.accessibility_name = I18n.t("Name of player %d") % (i + 1)
	le.add_theme_font_override("font", g.f_ui)
	le.add_theme_font_size_override("font_size", 18)
	le.add_theme_color_override("font_color", P.INK)
	le.add_theme_color_override("caret_color", P.INK)
	le.add_theme_stylebox_override("normal", Look.box(P.CARD, 12, P.PENCIL, 1, CLEAR, 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	le.add_theme_stylebox_override("focus", Look.focus_ring(P.INK, 12))
	le.text_submitted.connect(func(t: String) -> void: g.rename_player(i, t))
	le.focus_exited.connect(func() -> void: g.rename_player(i, le.text))
	v.add_child(le)


func _vine(height: float, animate: bool) -> Vine:
	var vine := Vine.new()
	vine.custom_minimum_size = Vector2(0, height)
	vine.setup(g.results, g.games, animate, g.screen.vine_words())
	return vine


func _switch(node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.add_theme_font_override("font", g.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", P.INK)
	b.custom_minimum_size.y = 48
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.dress_switch(b, P.SAGE, Color("#8C8077"), P.WHITE)
	b.toggled.connect(cb)
	return b


## The kit adds its sound, vibration, larger text and contrast switches from English keys: let
## Godot translate their text, and translate what a screen reader says. The statistics switch
## joins them a moment later, and only in store builds.
func _localize_kit(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for n in v.find_children(pattern, "BaseButton", true, false):
			_translate_switch(n)
			var home: Node = n.get_parent()
			if not home.child_entered_tree.is_connected(_on_switch_added):
				home.child_entered_tree.connect(_on_switch_added)


func _on_switch_added(n: Node) -> void:
	if n is BaseButton and n.name == &"TelemetryShareToggle":
		_translate_switch(n)


func _translate_switch(n: Node) -> void:
	var b := n as Button
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── language ────────────────────────────────────────────────────────────────
func _language_name(code: String) -> String:
	return I18n.t("Device language") if code == "" else I18n.name_of(code)


## The device's language first, then each shipped language in its own name.
func open_language() -> void:
	g.font_fallbacks(true)
	var parts := _sheet("language", 0.74)
	_return_focus = g.menu_button
	Look.label(parts[0], I18n.t("Language"), g.f_display, 28, P.TERRACOTTA)
	for code in [""] + I18n.offered().map(func(p: Array) -> String: return p[0]):
		_choice(parts[0], _language_name(code), _pick_language.bind(code), g.lang == code)
	_button(parts[1], I18n.t("Back"), open_menu)


func _pick_language(code: String) -> void:
	g.set_language(code)
	g.relocalize()
	g.sheets.open_menu(false)


# ── the count of all dice ───────────────────────────────────────────────────
func open_dice() -> void:
	var parts := _sheet("dice", 0.74)
	_return_focus = g.menu_button
	var v: VBoxContainer = parts[0]
	Look.label(v, I18n.t("Are the dice fair?"), g.f_display, 28, P.TERRACOTTA)
	var mine: int = _sum(g.rolled[0])
	var hers: int = _sum(g.rolled[1])
	if mine + hers > 0:
		_text(v, I18n.t("Every die rolled on this device since version 1.1. The dashed line is one in six."))
		var tally := TallyView.new()
		tally.name = "TallyView"
		tally.setup(g.rolled[0], g.rolled[1], g.f_ui_bold, 16)
		tally.accessibility_name = "%s: %s. %s: %s." % [I18n.t("Players: %d dice") % mine, _spoken(g.rolled[0]), I18n.t("Maren: %d dice") % hers, _spoken(g.rolled[1])]
		v.add_child(tally)
		_legend(v, I18n.t("Players: %d dice") % mine, false)
		if hers > 0:
			_legend(v, I18n.t("Maren: %d dice") % hers, true)
		if mine + hers < 600:
			_text(v, I18n.t("With few dice the bars are uneven. They level out over many games."))
	else:
		_text(v, I18n.t("Every die rolled from now on is counted here."))
	_text(v, I18n.t("All dice of a game are fixed when it starts. Your score, your choices and Undo never change them."))
	_text(v, I18n.t("With the same dice for both, every place on the tray has one set value for each roll, the same for you and Maren. What you keep decides which ones you see. She cannot look ahead."))
	_button(parts[1], I18n.t("Back"), open_menu)


func _sum(counts: Array) -> int:
	return counts.reduce(func(a: int, b: int) -> int: return a + b, 0)


func _spoken(counts: Array) -> String:
	var out: Array[String] = []
	for f in 6:
		out.append("%d × %d" % [f + 1, counts[f]])
	return ", ".join(out)


func _legend(v: Control, text: String, hatched: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var chip := Control.new()
	chip.custom_minimum_size = Vector2(26, 20)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.clip_contents = true
	chip.draw.connect(func() -> void:
		chip.draw_rect(Rect2(Vector2.ZERO, chip.size), P.SAGE if hatched else P.TERRACOTTA)
		if hatched:
			for x in range(-20, 26, 7):
				chip.draw_line(Vector2(x, 20), Vector2(x + 20, 0), P.INK, 1.5, true))
	row.add_child(chip)
	_text(row, text)


# ── help, zero ──────────────────────────────────────────────────────────────
func open_help(return_focus: Control = null) -> void:
	var parts := _sheet("help", 0.74)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	_scroll.name = "HelpScroll"
	HelpSheet.fill(parts[0], g, g.why_text())
	_button(parts[1], I18n.t("Close"), close_all).name = "HelpClose"


func confirm_zero(box: String) -> void:
	var v: VBoxContainer = _sheet("zero", 0.0)[0]
	_return_focus = g.card_view.row(box)
	_center(v, I18n.t("%s: take zero?") % Words.box(box), g.f_display, 26, P.TERRACOTTA)
	_center(v, I18n.t("These dice give nothing there. You can take it back until the next roll."), g.f_ui, 17)
	_focus_later(_button(v, I18n.t("Choose another box"), close_all, "primary", false, 18))
	_button(v, I18n.t("Take the zero"), func() -> void:
		close_all()
		g.score_box(box, true))


# ── result ──────────────────────────────────────────────────────────────────
func show_summary() -> void:
	if not g.is_over() or g.win_shown:
		return
	g.win_shown = true
	var v: VBoxContainer = _sheet("result", 0.0)[0]
	_return_focus = g.roll_key
	var t0: int = g.total_of(0)
	var t1: int = g.total_of(1)
	var solo: bool = g.mode == P.MODE_SOLO
	_center(v, _result_title(t0, t1), g.f_display, 30, P.TERRACOTTA)
	if solo:
		_center(v, str(t0), g.f_num, 60)
		_center(v, _result_line(t0), g.f_ui_bold, 18)
		par_label = _center(v, "", g.f_ui, 17)
		par_label.name = "ParLabel"
		par_label.visible = g.traced
		if g.traced and not g.par.known():
			g.par.begin(g.seed_no, g.style, g.is_instant())
		show_par(g.par.total)
	else:
		_score_line(v, 0, t0, t0 >= t1)
		_score_line(v, 1, t1, t1 >= t0)
		if g.shared:
			_center(v, I18n.t("Same dice, different choices."), g.f_ui, 17)
	v.add_child(_vine(100.0, not g.reduced_motion and not g.is_instant()))
	if g.new_bird > 0:
		_center(v, I18n.t("Games finished: %d. A bird has settled in.") % g.new_bird, g.f_ui_bold, 17).name = "BirdLine"
	_result_keys(v)


func _result_title(t0: int, t1: int) -> String:
	if g.mode == P.MODE_SOLO:
		return I18n.t("Your best yet") if g.new_best and g.games > 1 else (I18n.t("Dice of the day") if g.day >= 0 else I18n.t("Card full"))
	if t0 == t1:
		return I18n.t("A tie")
	if g.mode == P.MODE_MAREN:
		return I18n.t("You win") if t0 > t1 else I18n.t("Maren wins")
	return I18n.t("%s wins") % g.name_of(0 if t0 > t1 else 1)


func _result_line(t0: int) -> String:
	if g.replay:  # known dice never set a best
		return I18n.t("Last time with these dice: %d") % g.before if g.before >= 0 else I18n.t("Best: %d") % int(g.best[g.style])
	return g.screen.heading() if g.new_best else I18n.t("Best: %d") % maxi(t0, int(g.best[g.style]))


func _score_line(v: Control, i: int, total: int, ahead: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	Look.label(row, g.name_of(i), g.f_ui_bold, 20, P.INK)
	var n := Look.label(row, str(total), g.f_num, 44 if ahead else 30, P.INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
	n.size_flags_horizontal = Control.SIZE_SHRINK_END


## Maren's total with the same dice arrives a moment after the card opens.
func show_par(total: int) -> void:
	if par_label != null and is_instance_valid(par_label):
		par_label.text = I18n.t("Maren with your dice: %d") % total if total >= 0 else I18n.t("Maren is adding up")


func _result_keys(v: Control) -> void:
	if g.day >= 0:
		_focus_later(_button(v, I18n.t("Back to your own game"), func() -> void:
			close_all()
			g.leave_daily(), "primary", false, 20))
	else:
		_focus_later(_button(v, I18n.t("New game"), func() -> void:
			close_all()
			g.start_game(g.mode, g.style), "primary", false, 20))
		if not g.daily_done.has(g.today()):
			_button(v, I18n.t("Dice of the day"), func() -> void:
				close_all()
				g.play_daily()).name = "DailyButton"
	if g.traced:
		_button(v, I18n.t("Same dice again"), func() -> void:
			close_all()
			g.play_again_same_dice()).name = "SameDiceButton"
	_button(v, I18n.t("Look at the card"), close_all)


func _focus_later(b: Control) -> void:
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


## Game-end moment: the winner's plate pops, a burst, totals count up, then the result card.
## Motion only; the result is already recorded.
func ceremony() -> void:
	if not g.is_inside_tree() or not g.is_over():
		return
	var w := 1 if g.mode != P.MODE_SOLO and g.total_of(1) > g.total_of(0) else 0
	var plate: Control = g.screen.plate_box[w]
	g.motion.pop(plate, 1.0)
	Feedback.play("solve", g)
	g.motion.celebrate(g.fx_layer, plate.get_global_rect().get_center(), [P.SUN, P.TERRACOTTA, P.SAGE, P.IVORY])
	for i in range(g.nplayers()):
		g.screen.count_up(i, g.total_of(i))
	var wait: float = 0.0 if g.reduced_motion or g.is_instant() else 0.75
	g.get_tree().create_timer(wait).timeout.connect(func() -> void:
		if not is_open():  # never over a sheet the player is reading; "See result" is still there
			show_summary())
