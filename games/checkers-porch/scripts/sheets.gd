extends RefCounted
## Sheets for Checkers Porch: the Menu (opponent, rules, switches, records, language), the
## result card with the look back after a loss, the help sheet and the new-game question.
## Reads and writes game state through `g` (main.gd); owns only sheet nodes.

const P = preload("res://scripts/palette.gd")
const AI = preload("res://scripts/ai.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Ledger = preload("res://scripts/ledger.gd")
const Save = preload("res://scripts/save.gd")
const Fit = preload("res://scripts/fit.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const Icons = preload("res://scripts/icons.gd")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/checkers-porch/"

var g: Control
var sheet_layer: Control
var page := ""  # the open sheet: menu, language, confirm, help, result; "" when none is
## Opens the menu's web links. Tests replace it to capture the address.
var open_url: Callable = OS.shell_open
## The control that had focus when the help sheet opened; closing any sheet gives it back.
var _return_focus: Control = null
var _look_box: VBoxContainer = null
var opened_ms := 0
## A tap meant for the board does not close the result that has just come up.
const RESULT_GUARD_MS := 700


func _init(owner: Control) -> void:
	g = owner


## A plain or primary key-style button with a 48 px minimum and 18 px label.
static func make_button(parent: Node, text: String, cb: Callable, primary: bool, min_size: Vector2, font: Font) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language takes a second line
	var states: Dictionary
	if primary:
		states = {"normal": Look.key(P.BRASS, 14, P.BRASS_EDGE, 3),
			"hover": Look.key(P.LANTERN, 14, P.BRASS_EDGE, 3),
			"pressed": Look.key(Color("#D39E33"), 14, P.BRASS_EDGE, 1),
			"disabled": Look.box(P.HAINT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.IVORY, 14), "ink": P.INK, "ink_disabled": P.MIST}
	else:
		states = {"normal": Look.key(P.HAINT_DEEP, 14, P.EDGE, 2),
			"hover": Look.key(Color("#2F4C5F"), 14, P.EDGE, 2),
			"pressed": Look.key(Color("#1B2C39"), 14, P.EDGE, 1),
			"disabled": Look.box(P.HAINT, 14, P.EDGE, 1),
			"focus": Look.focus_ring(P.LANTERN, 14), "ink": P.IVORY, "ink_disabled": Color("#9FB0BA")}
	Look.dress(b, states, font, 18)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _button(parent: Node, text: String, cb: Callable, primary: bool = false) -> Button:
	return make_button(parent, text, cb, primary, Vector2(0, 52), g.f_ui_bold)


## Removes every sheet. Gives focus back to the control that opened the help sheet, if any,
## whichever way the sheet closed (Close, a tap outside, or a new sheet).
func close_all() -> void:
	_clear()
	g.on_sheets_closed()


func _clear() -> void:
	for c in sheet_layer.get_children():
		sheet_layer.remove_child(c)
		c.queue_free()
	page = ""
	_look_box = null
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var back := _return_focus
	_return_focus = null
	if back != null and is_instance_valid(back) and back.is_visible_in_tree():
		back.grab_focus()


## Android's Back: the language list returns to the Menu, any other sheet closes.
func back() -> void:
	if page == "language":
		open_menu(false)
	else:
		close_all()


func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if page == "result" and Time.get_ticks_msec() - opened_ms < RESULT_GUARD_MS:
			return
		close_all()


## A sheet as high as its content; it scrolls once that would pass most of the window. The
## box to fill is returned; buttons that must stay in sight go into `foot(v)`.
func _sheet(id: String, bottom: bool, animate: bool = true) -> VBoxContainer:
	_clear()
	page = id
	opened_ms = Time.get_ticks_msec()
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	g.scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # keys stay in the sheet
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.HAINT_DEEP, 18, P.EDGE, 1, P.SHADOW, 24, Vector2(0, 8), Vector4(16, 16, 16, 16)))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 8
		panel.offset_right = -8
		panel.offset_bottom = -8
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(minf(g.get_viewport_rect().size.x - 24, 440), 0)
	sheet_layer.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var inset := MarginContainer.new()  # keeps text and buttons clear of the scroll bar
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left" if _rtl() else "margin_right", 10)
	inset.add_theme_constant_override("margin_right" if _rtl() else "margin_left", 3)
	inset.add_theme_constant_override("margin_bottom", 4)
	sc.add_child(inset)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	inset.add_child(v)
	var fit := func() -> void:
		if is_instance_valid(g) and is_instance_valid(sc) and is_instance_valid(outer) and sc.is_inside_tree():
			var others: float = outer.get_combined_minimum_size().y - sc.get_combined_minimum_size().y
			sc.custom_minimum_size.y = minf(inset.get_combined_minimum_size().y, g.get_viewport_rect().size.y * 0.88 - 32.0 - others)
	inset.minimum_size_changed.connect(fit)
	outer.child_entered_tree.connect(func(_n: Node) -> void: fit.call_deferred())
	fit.call_deferred()
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		g.create_tween().tween_property(panel, "modulate:a", 1.0, 0.18)
	return v


## The part of a sheet under its scrolling body.
func _foot(v: VBoxContainer) -> VBoxContainer:
	return v.get_parent().get_parent().get_parent() as VBoxContainer


func _rtl() -> bool:
	return I18n.direction() == Control.LAYOUT_DIRECTION_RTL


func _text(parent: Node, text: String, size: int = 17, color: Color = P.MIST) -> Label:
	var l := Look.label(parent, text, g.f_ui, size, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_direction = Control.TEXT_DIRECTION_INHERITED
	return l


func _caps(parent: Node, text: String) -> Label:
	var l := Look.label(parent, text, g.f_ui_bold, 16, P.LANTERN)
	l.uppercase = true
	return l


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(animate: bool = true) -> void:
	var v := _sheet("menu", true, animate)
	Look.label(v, I18n.t("Menu"), g.f_display, 28, P.IVORY)
	_caps(v, I18n.t("Next game against"))
	_opponents(v)
	if g.two_player:
		_text(v, I18n.t("Changes start with your next game. This game is two players."), 16)
	else:
		_text(v, I18n.t("Changes start with your next game. This game is against %s.") % P.name_of(g.opponent), 16)
	_button(v, I18n.t("New game"), g._on_new_game)
	_caps(v, I18n.t("Rules and help"))
	_switch(v, "JumpsRequiredToggle", I18n.t("Jumps are required"), g.jumps_required, g.set_jumps_required)
	_text(v, I18n.t("Off plays casual checkers: a jump is optional."), 16)
	_switch(v, "ShowRiskToggle", I18n.t("Show pieces at risk"), g.show_risk, g.set_show_risk)
	_text(v, I18n.t("Marks your pieces that could be jumped next turn."), 16)
	_caps(v, I18n.t("Settings"))
	_switch(v, "ReduceMotionToggle", I18n.t("Reduce motion"), g.reduced_motion, g.set_reduced_motion)
	Feedback.attach_toggles(g)
	_localize_kit(v)
	var lang := _button(v, I18n.t("Language: %s") % _language_label(), open_languages)
	lang.name = "LanguageButton"
	_records(v)
	_caps(v, I18n.t("How to play"))
	_text(v, I18n.t(P.HOW_TO))
	_button(v, I18n.t("Replay tips"), g.replay_tips)
	_text(v, I18n.t(P.NO_ADS), 16)
	_button(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_button(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_button(_foot(v), I18n.t("Close"), close_all)


## Six neighbours from easygoing to expert, then two players. The chosen one is filled and ticked.
func _opponents(v: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = _columns()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for i in AI.LEVEL_ORDER:
		var on: bool = g.next_opponent == i and not g.next_two_player
		var b := _button(grid, "%s\n%s" % [P.NEIGHBOURS[i], P.temperament(i)], g.pick_neighbour.bind(i), on)
		b.name = "Neighbour%d" % i
		b.custom_minimum_size = Vector2(88, 60)
		b.add_theme_font_size_override("font_size", 16)
		var told := "%s, %s" % [P.NEIGHBOURS[i], P.temperament(i)]
		b.accessibility_name = I18n.t("%s, selected") % told if on else told
		if on:
			b.add_child(Icons.new("tick", P.INK))
	var two := _button(v, I18n.t("Two players · one phone"), g.pick_two_player, g.next_two_player)
	two.accessibility_name = I18n.t("Two players on one phone")
	if g.next_two_player:
		two.add_child(Icons.new("tick", P.INK))


## As many columns as the longest word allows, at the size it is shown.
func _columns() -> int:
	var widest := 0.0
	for i in AI.LEVEL_ORDER:
		for word in (P.temperament(i) + " " + P.NEIGHBOURS[i]).split(" "):
			widest = maxf(widest, g.f_ui_bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Fit.px(16)).x)
	var room: float = minf(g.get_viewport_rect().size.x - 16.0, 2000.0) - 32.0 - 26.0
	return clampi(int((room + 8.0) / (widest + 30.0 + 8.0)), 1, 3)


func _records(v: VBoxContainer) -> void:
	_caps(v, I18n.t("Records"))
	var any := false
	for i in AI.LEVEL_ORDER:
		var w := Save.at(g.wins, i)
		var l := Save.at(g.losses, i)
		var d := Save.at(g.draws, i)
		if w + l + d == 0:
			continue
		any = true
		var line: String = P.NEIGHBOURS[i] + " · " + I18n.t("Won %d · Lost %d · Drawn %d") % [w, l, d]
		if Save.at(g.fewest, i) > 0:
			line += "\n" + I18n.t("Quickest win: %d moves") % Save.at(g.fewest, i)
		_text(v, line, 16, P.IVORY)
	if not any:
		_text(v, I18n.t("No finished games yet."), 16)
	_caps(v, I18n.t("Porch ledger"))
	var got: Array = Ledger.earned(g.wins, g.best_kings)
	for id in Ledger.IDS:
		var done: bool = got.has(id)
		var name_text := I18n.t(Ledger.TITLES[id])
		_text(v, (I18n.t("Done: %s") if done else I18n.t("Not yet: %s")) % name_text, 16, P.IVORY if done else P.MIST)


func _switch(parent: Node, node_name: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.name = node_name
	b.text = text
	b.button_pressed = on
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", g.f_ui_bold)
	b.add_theme_font_size_override("font_size", 18)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, P.IVORY)
	b.custom_minimum_size.y = 48
	Look.dress_switch(b, P.BRASS, Color("#4D6B5E"), P.IVORY)
	b.toggled.connect(cb)
	parent.add_child(b)
	return b


## The kit adds its own switches with English labels; these are its texts in our table. The
## statistics switch joins them a moment later, and only in store builds.
func _localize_kit(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for n in v.find_children(pattern, "BaseButton", true, false):
			_translate_switch(n)
	if not v.child_entered_tree.is_connected(_on_switch_added):
		v.child_entered_tree.connect(_on_switch_added)


func _on_switch_added(n: Node) -> void:
	if n is BaseButton and n.name == &"TelemetryShareToggle":
		_translate_switch(n)


func _translate_switch(n: Node) -> void:
	var b := n as BaseButton
	b.set("text", I18n.t(str(b.get("text"))))
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── language ────────────────────────────────────────────────────────────────
func _language_label() -> String:
	if g.lang == "":
		return I18n.t("Device language") + " · " + I18n.name_of(TranslationServer.get_locale())
	return I18n.name_of(g.lang)


func open_languages() -> void:
	var v := _sheet("language", true, false)
	# Every language is written in its own script, so this list needs the letters of all.
	var font := (g.f_ui_bold as Font).duplicate() as Font
	I18n.attach_fallbacks([font], true)
	Look.label(v, I18n.t("Language"), g.f_display, 28, P.IVORY)
	var rows: Array = [["", I18n.t("Device language")]] + I18n.offered()
	for row in rows:
		var on: bool = g.lang == row[0]
		var b := make_button(v, row[1], g.set_language.bind(row[0]), on, Vector2(0, 52), font)
		b.name = "Lang_" + (row[0] if row[0] != "" else "device")
		b.accessibility_name = I18n.t("%s, selected") % row[1] if on else row[1]
		if on:
			b.add_child(Icons.new("tick", P.INK))
	_button(_foot(v), I18n.t("Back"), open_menu.bind(false)).name = "LanguageBack"


# ── questions and help ──────────────────────────────────────────────────────
func confirm_new_game() -> void:
	var v := _sheet("confirm", false, true)
	_text(v, I18n.t(P.NEW_GAME_CONFIRM), 18, P.IVORY)
	_button(v, I18n.t("Start new game"), g.new_game_confirmed, true)
	_button(v, I18n.t("Keep playing"), close_all)


## The "?" help sheet: how to play, the key for the board's marks and the last hint's "Why?".
## return_focus is the control that had focus before the sheet opened.
func show_help(why_text: String, return_focus: Control) -> void:
	var v := _sheet("help", false, true)
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	HelpSheet.fill(v, g, why_text)
	var close := _button(_foot(v), I18n.t("Close"), g.close_help, true)
	close.name = "HelpClose"
	close.accessibility_name = I18n.t("Close")
	close.grab_focus()


# ── result ──────────────────────────────────────────────────────────────────
## `info`: res, moves, kings, level, fresh (new milestones), next (suggested level or -1),
## why (rules.gd draw_reason) and practice (the game does not count).
func show_result(info: Dictionary) -> void:
	var v := _sheet("result", false, true)
	var opp := P.name_of(info["level"])
	var head := I18n.t("You won.")
	var line := I18n.t("Moves: %d · Kings crowned: %d") % [info["moves"], info["kings"]]
	if info["res"] == "loss":
		head = I18n.t("%s won this one.") % opp
		line = ""
	elif info["res"] == "draw":
		head = I18n.t("A draw.")
		line = _draw_line(info["why"])
	Look.label(v, head, g.f_display, 30, P.IVORY).text_direction = Control.TEXT_DIRECTION_INHERITED
	if line != "":
		_text(v, line, 18)
	if info["practice"]:
		_text(v, I18n.t("Played on from an earlier turn, so it is not counted."), 17)
	var fresh: Array = info["fresh"]
	if not fresh.is_empty():
		var names: Array = fresh.map(func(id: String) -> String: return I18n.t(Ledger.TITLES[id]))
		_text(v, I18n.t("New on the ledger: %s.") % ", ".join(PackedStringArray(names)), 18, P.LANTERN)
	if info["res"] == "loss":
		_look_box = VBoxContainer.new()
		_look_box.name = "LookBack"
		_look_box.add_theme_constant_override("separation", 10)
		v.add_child(_look_box)
		_text(_look_box, I18n.t("Looking for the last turn where you were level…"), 17)
	var next: int = info["next"]
	if next >= 0:
		_button(v, I18n.t("Play %s next") % P.NEIGHBOURS[next], g.play_next.bind(next), info["res"] == "win")
	_button(v, I18n.t("Play again"), g.new_game_confirmed, next < 0 and info["res"] != "loss")
	_button(v, I18n.t("Choose a neighbour"), open_menu.bind(false))


## The answer of the look back arrives while the card is open.
func show_look_back(found: Dictionary) -> void:
	if _look_box == null or not is_instance_valid(_look_box):
		return
	for c in _look_box.get_children():
		_look_box.remove_child(c)
		c.queue_free()
	if found.is_empty():
		_text(_look_box, I18n.t("No single turn decided this one."), 17)
		return
	_text(_look_box, I18n.t("At your turn %d you were still level.") % found["turn"], 18, P.IVORY)
	var b := _button(_look_box, I18n.t("Play on from there"), g.go_back, true)
	b.name = "GoBackButton"


static func _draw_line(why: String) -> String:
	if why == "repeat":
		return I18n.t("The same position came up three times.")
	return I18n.t("80 moves passed with no capture and no man moved.")


## Result card for a two-player game: res is "dark", "light" or "draw"; plies counts moves made.
func show_two_result(res: String, plies: int, why: String = "") -> void:
	var v := _sheet("result", false, true)
	var head := I18n.t("A draw.")
	if res == "dark":
		head = I18n.t("Dark wins.")
	elif res == "light":
		head = I18n.t("Light wins.")
	Look.label(v, head, g.f_display, 30, P.IVORY).text_direction = Control.TEXT_DIRECTION_INHERITED
	_text(v, _draw_line(why) if res == "draw" else I18n.t("Moves: %d") % plies, 18)
	_button(v, I18n.t("Play again"), g.new_game_confirmed, true)
	_button(v, I18n.t("Choose an opponent"), open_menu.bind(false))
