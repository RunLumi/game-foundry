extends RefCounted
## Every sheet over the game: menu, opponents, house rules, people at the real table, result, score
## sheet, fair dice, help, language and backup. Reads and changes the state through `g` (main.gd).

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Match = preload("res://scripts/match.gd")
const Records = preload("res://scripts/records.gd")
const Screen = preload("res://scripts/screen.gd")
const Bone = preload("res://scripts/bone.gd")
const Paper = preload("res://scripts/paper.gd")
const Signs = preload("res://scripts/signs.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Look = preload("res://scripts/kit/skin.gd")
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/farkle-table/"
const CLEAR := Color(0, 0, 0, 0)
## Where Back and Close lead: to the menu from its own pages, else to the game.
const FROM_MENU := ["language", "fair", "backup", "rules", "opponents"]

var g: Control
var page := ""
var open_url: Callable = OS.shell_open
var people: Array = []
var came := ""              # the sheet House rules was opened from
## Height of the system keyboard in pixels of the window; a test puts its own number here.
var keyboard: Callable = func() -> int:
	return DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
var _panel: PanelContainer
var _lift := 0.0
var _settling := 0
var _full := 0.0           # height of the scrolling part without a keyboard
var _scroll: ScrollContainer
var _return_focus: Control
var _told: Label


func _init(owner: Control) -> void:
	g = owner


# ── frame ───────────────────────────────────────────────────────────────────
func is_open() -> bool:
	return page != ""


func close_all() -> void:
	for c in g.sheet_layer.get_children():
		g.sheet_layer.remove_child(c)
		c.queue_free()
	g.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if page == "language":
		g.font_fallbacks()  # the list borrowed fonts for every script
	page = ""
	_scroll = null
	_panel = null
	_lift = 0.0
	_told = null
	var to := _return_focus
	_return_focus = null
	if to != null and is_instance_valid(to) and to.is_visible_in_tree():
		to.grab_focus()


func back() -> void:
	if page == "rules" and came == "people":
		open_people(false)
	elif page == "rules" and came == "help":
		open_help(false)
	elif page in FROM_MENU:
		open_menu(false)
	else:
		close_all()


func _on_dim(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close_all()


## A sheet from the lower edge: [scrolling body, fixed foot]. `share` of the screen's height at most.
func _sheet(name: String, heading: String, animate: bool, share: float = 0.78) -> Array:
	_return_focus = null
	close_all()
	page = name
	g.sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.06, 0.045, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim)
	g.sheet_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.FELT_DEEP, 16, P.WALNUT, 4, P.SHADOW, 20, Vector2(0, 6), Vector4(14, 12, 14, 12)))
	g.sheet_layer.add_child(panel)
	_panel = panel
	var view: Vector2 = g.get_viewport_rect().size
	var width := minf(view.x - 16.0, 560.0)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -width / 2.0
	panel.offset_right = width / 2.0
	panel.offset_top = -10.0
	panel.offset_bottom = -10.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 9)
	panel.add_child(all)
	Look.label(all, heading, g.f_display, 26, P.IVORY)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(_scroll)
	var rim := MarginContainer.new()
	rim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rim.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 12)
	_scroll.add_child(rim)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	rim.add_child(body)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	all.add_child(foot)
	panel.layout_direction = I18n.direction()
	# As tall as it needs to be, up to its share; measured once the text has wrapped.
	var mine := _scroll
	var fit := func() -> void:
		if is_instance_valid(mine) and is_instance_valid(rim):
			var rest: float = panel.get_combined_minimum_size().y - mine.get_combined_minimum_size().y
			var height := maxf(96.0, minf(rim.get_combined_minimum_size().y, view.y * share - rest))
			if mine == _scroll:
				_full = height
				if _lift > 0.0:
					return
			mine.custom_minimum_size.y = height
	rim.minimum_size_changed.connect(fit)
	foot.minimum_size_changed.connect(fit)
	mine.custom_minimum_size.y = 120.0
	fit.call_deferred()
	if animate and not g.reduced_motion and g.is_inside_tree():
		panel.modulate.a = 0.0
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.16)
	return [body, foot]


func _key(v: Control, text: String, cb: Callable, kind: String = "plain", px: int = 18) -> Button:
	var b: Button = g.screen.button(v, text, cb, kind, px)
	b.custom_minimum_size.y = 48
	return b


func _close(foot: Control) -> void:
	var back_to_menu := page in FROM_MENU
	_key(foot, I18n.t("Back") if back_to_menu else I18n.t("Close"), back)


func _caps(v: Control, text: String) -> void:
	Look.label(v, text, g.f_bold, 16, P.BRASS)


func _say(v: Control, text: String, px: int = 17, color: Color = P.IVORY) -> Label:
	return Look.label(v, text, g.f_text, px, color)


func _row(v: Control, gap: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	v.add_child(row)
	return row


func _switch(v: Control, text: String, on: bool, cb: Callable, node_name: String = "") -> CheckButton:
	var b := CheckButton.new()
	if node_name != "":
		b.name = node_name
	b.text = text
	b.accessibility_name = text
	b.button_pressed = on
	b.custom_minimum_size.y = 48
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", g.f_bold)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", P.IVORY)
	Look.dress_switch(b, P.BRASS, Color("#4D6B5E"), P.IVORY)
	b.toggled.connect(cb)
	v.add_child(b)
	return b


func _die(v: Control, value: int, px: float, held: bool = false, marked: bool = false) -> Bone:
	var d := Bone.new()
	d.show_value(value)
	d.held = held
	d.marked = marked
	d.custom_minimum_size = Vector2(px, px)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.disabled = true
	d.focus_mode = Control.FOCUS_NONE
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	return d


## Opens the same page again and stays where it was scrolled.
func _again(opener: Callable) -> void:
	var at := _scroll.scroll_vertical if _scroll != null else 0
	opener.call(false)
	var mine := _scroll
	(func() -> void:
		if not is_instance_valid(mine) or not mine.is_inside_tree():
			return
		await mine.get_tree().process_frame
		if is_instance_valid(mine):
			mine.scroll_vertical = at).call_deferred()


## While somebody types a name the sheet stands on the keyboard, and the field stays in sight.
func follow_keyboard() -> void:
	if page != "people" or _panel == null or not is_instance_valid(_panel):
		return
	var view: Vector2 = g.get_viewport_rect().size
	var lift := float(keyboard.call()) * view.y / maxf(1.0, g.get_window().size.y)
	# The sheet takes its new size a moment later; until then keep the field in sight.
	var field := g.get_viewport().gui_get_focus_owner()
	if _settling > 0:
		_settling -= 1
		if lift > 0.0 and field is LineEdit and _scroll.is_ancestor_of(field):
			_scroll.ensure_control_visible(field)
	if is_equal_approx(lift, _lift):
		return
	_settling = 8
	_lift = lift
	_panel.offset_top = -10.0 - lift
	_panel.offset_bottom = -10.0 - lift
	var rest := _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = _full if lift <= 0.0 else clampf(view.y * 0.93 - lift - rest, 64.0, maxf(64.0, _full))


# ── menu ────────────────────────────────────────────────────────────────────
func open_menu(animate: bool = true) -> void:
	var parts := _sheet("menu", I18n.t("Menu"), animate)
	_return_focus = g.screen.menu_button
	var v: VBoxContainer = parts[0]
	_key(v, I18n.t("New match"), open_opponents, "primary", 20).name = "NewMatch"
	_key(v, "%s: %s" % [I18n.t("House rules"), Words.rules_name(g.house)], func() -> void: _to_rules("menu")).name = "HouseRules"
	_key(v, I18n.t("Are the dice fair?"), open_fair).name = "FairDice"
	_records(v)
	_caps(v, I18n.t("Settings"))
	_switch(v, I18n.t("Reduce motion"), g.reduced_motion, g.set_reduced_motion, "ReduceMotionToggle")
	Feedback.attach_toggles(g)
	_localize_kit(v)
	_key(v, "%s: %s" % [I18n.t("Language"), I18n.t("as on the phone") if g.lang == "" else I18n.name_of(g.lang)], open_language).name = "LanguageRow"
	_key(v, I18n.t("Backup"), open_backup).name = "BackupRow"
	_key(v, I18n.t("Show the tips again"), g.replay_tips)
	_say(v, I18n.t("No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."), 16, P.CHALK)
	_key(v, I18n.t("Privacy policy"), func() -> void: open_url.call(PRIVACY_URL)).name = "PrivacyButton"
	_key(v, I18n.t("Support"), func() -> void: open_url.call(SUPPORT_URL)).name = "SupportButton"
	_close(parts[1])


func _records(v: Control) -> void:
	var r: RefCounted = g.records
	_caps(v, I18n.t("Your table"))
	_say(v, I18n.t("Matches finished: %d") % r.games)
	if r.best_turn > 0:
		_say(v, I18n.t("Best turn: %s") % P.fmt(r.best_turn))
	if r.fewest_turns > 0:
		_say(v, I18n.t("Quickest win: %d turns") % r.fewest_turns)
	if r.wins.max() > 0:
		_say(v, "%s: %s" % [I18n.t("Wins"), "  ".join(PackedStringArray(range(4).map(func(i: int) -> String: return "%s %d" % [P.NAMES[i], r.wins[i]])))])
	for h in r.history:
		_say(v, "%s  %s : %s" % [I18n.t("Won") if h[0] else I18n.t("Lost"), P.fmt(h[1]), P.fmt(h[2])], 16, P.CHALK)


## The kit adds its switches from English keys: let Godot translate their text, and translate what a
## screen reader says. The statistics switch joins them a moment later, and only in store builds.
func _localize_kit(v: Node) -> void:
	for pattern in ["Feedback*Toggle", "Display*Toggle"]:
		for n in v.find_children(pattern, "BaseButton", true, false):
			_translate_switch(n)
	v.child_entered_tree.connect(func(n: Node) -> void:
		if n is BaseButton and n.name == &"TelemetryShareToggle":
			_translate_switch(n))


func _translate_switch(n: Node) -> void:
	var b := n as Button
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.accessibility_name = I18n.t(b.accessibility_name)
	b.accessibility_description = I18n.t(b.accessibility_description)


# ── a new match ─────────────────────────────────────────────────────────────
func open_opponents(animate: bool = true) -> void:
	var parts := _sheet("opponents", I18n.t("Who sits with you?"), animate, 0.9)
	var v: VBoxContainer = parts[0]
	var full: bool = g.chosen.size() >= 3
	for i in 4:
		var on: bool = i in g.chosen
		var b := _switch(v, "%s: %s" % [P.NAMES[i], I18n.t(Words.ABOUT[i])], on, func(_x: bool) -> void: _seat(i), "Seat%d" % i)
		b.disabled = full and not on
	var here: int = g.chosen.count(Match.PERSON)
	for k in 3:
		var on := k < here
		var b := _switch(v, I18n.t("Player %d, on this phone") % (k + 2), on, func(x: bool) -> void: _seat_person(x), "Person%d" % k)
		b.disabled = (k != here and k != here - 1) or (full and not on)
	_caps(v, I18n.t("First to"))
	var row := _row(v)
	for goal in R.CHOICES["goal"]:
		var b := _key(row, P.fmt(goal), func() -> void:
			g.house["goal"] = goal
			_untouched_take_rules()
			g.persist()
			_again(open_opponents), "primary" if g.house["goal"] == goal else "plain")
		b.accessibility_description = I18n.t("chosen") if g.house["goal"] == goal else ""
	_say(v, "%s: %s" % [I18n.t("House rules"), Words.rules_name(g.house)], 16, P.CHALK)
	if g.started():
		_say(v, I18n.t("This ends the match on the table."), 17, P.IVORY)
	_key(parts[1], I18n.t("Start"), g.new_match, "primary", 20).name = "StartMatch"
	_close(parts[1])


func _seat(i: int) -> void:
	if i in g.chosen:
		if g.chosen.size() > 1:
			g.chosen.erase(i)
	elif g.chosen.size() < 3:
		g.chosen.append(i)
	g.chosen.sort()
	g.persist()
	_again(open_opponents)


func _seat_person(on: bool) -> void:
	if on and g.chosen.size() < 3:
		g.chosen.append(Match.PERSON)
	elif not on and g.chosen.size() > 1:
		g.chosen.erase(Match.PERSON)
	g.chosen.sort()
	g.persist()
	_again(open_opponents)


func _to_rules(from: String) -> void:
	came = from
	open_rules()


# ── house rules ─────────────────────────────────────────────────────────────
func open_rules(animate: bool = true) -> void:
	var parts := _sheet("rules", I18n.t("House rules"), animate, 0.92)
	var v: VBoxContainer = parts[0]
	var row := _row(v)
	var now := R.preset_of(g.house)
	for name in ["table", "bonus"]:
		var b := _key(row, I18n.t("Table rules") if name == "table" else I18n.t("Bonus rules"), func() -> void:
			var goal: int = g.house["goal"]
			g.house = R.preset(name)
			g.house["goal"] = goal
			_rules_changed(), "primary" if now == name else "plain", 17)
		b.accessibility_description = I18n.t("chosen") if now == name else ""
	_say(v, I18n.t("Play it as your family does. Tap a value to change it. The computers, the hints and the score pad follow."), 16, P.CHALK)
	for key in Words.RULES:
		var line := _row(v)
		var what := _say(line, I18n.t(Words.RULES[key]))
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b := _key(line, Words.rule_value(key, g.house), func() -> void:
			var all: Array = R.CHOICES[key]
			g.house[key] = all[(all.find(g.house[key]) + 1) % all.size()]
			_rules_changed(), "ivory", 17)
		b.name = "Rule_" + key
		b.size_flags_stretch_ratio = 0.9
		b.accessibility_name = "%s: %s" % [I18n.t(Words.RULES[key]), b.text]
	if g.started() or (not g.pad.seats.is_empty() and not g.pad.log.is_empty() and not g.pad.over()):
		_say(v, I18n.t("Games already begun keep the rules they started with."), 16, P.CHALK)
	_close(parts[1])


## A match or a pad nobody has begun takes the new rules at once.
func _rules_changed() -> void:
	_untouched_take_rules()
	g.persist()
	g.render()
	_again(open_rules)


func _untouched_take_rules() -> void:
	if not g.started() and not g.game.over():
		g.game.start(g.house, [Match.PERSON] + g.chosen)
	if not g.pad.seats.is_empty() and g.pad.undo.is_empty() and g.pad.log.is_empty():
		g.pad.house = g.house.duplicate()
	g.render()


# ── people with real dice ───────────────────────────────────────────────────
func open_people(animate: bool = true) -> void:
	if people.is_empty():
		people = g.pad.seats.map(func(s: Dictionary) -> String: return s["name"])
		while people.size() < 2:
			people.append(I18n.t("Player %d") % (people.size() + 1))
	var parts := _sheet("people", I18n.t("Who is rolling?"), animate, 0.9)
	var v: VBoxContainer = parts[0]
	_say(v, I18n.t("You roll real dice, the phone keeps the score."), 16, P.CHALK)
	for i in people.size():
		_name_field(v, i)
	var row := _row(v)
	var fewer := _key(row, I18n.t("One fewer"), func() -> void:
		people.pop_back()
		_again(open_people))
	fewer.disabled = people.size() <= 1
	var more := _key(row, I18n.t("One more"), func() -> void:
		people.append(I18n.t("Player %d") % (people.size() + 1))
		_again(open_people))
	more.disabled = people.size() >= 8
	_key(v, "%s: %s" % [I18n.t("House rules"), Words.rules_name(g.house)], func() -> void: _to_rules("people"))
	if not g.pad.log.is_empty() and not g.pad.over():
		_say(v, I18n.t("This starts a new sheet. The one in use is torn off."))
	_key(parts[1], I18n.t("Start"), func() -> void:
		var clean: Array = []
		for i in people.size():
			var name := str(people[i]).strip_edges().left(16)
			clean.append(name if name != "" else I18n.t("Player %d") % (i + 1))
		people = []
		g.start_pad(clean), "primary", 20).name = "StartPad"
	_close(parts[1])


func _name_field(v: Control, i: int) -> void:
	var f := LineEdit.new()
	f.text = people[i]
	f.max_length = 16
	f.custom_minimum_size.y = 48
	f.select_all_on_focus = true
	f.accessibility_name = I18n.t("Name of player %d") % (i + 1)
	f.add_theme_font_override("font", g.f_bold)
	f.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "caret_color", "font_selected_color"]:
		f.add_theme_color_override(c, P.PAPER_INK)
	f.add_theme_color_override("selection_color", P.BRASS)
	f.add_theme_stylebox_override("normal", Look.box(P.PAPER, 6, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(12, 8, 12, 8)))
	f.add_theme_stylebox_override("focus", Look.focus_ring(P.BRASS, 6))
	f.text_changed.connect(func(t: String) -> void:
		if i < people.size():
			people[i] = t)
	var slip := PanelContainer.new()
	slip.add_theme_stylebox_override("panel", Look.box(P.PAPER, 6, P.PAPER_LINE, 1, CLEAR, 0, Vector2.ZERO, Vector4.ZERO))
	slip.add_child(f)
	v.add_child(slip)


# ── the whole score sheet ───────────────────────────────────────────────────
func open_sheet(animate: bool = true) -> void:
	var race: RefCounted = g.pad if g.on_pad else g.game
	var parts := _sheet("sheet", I18n.t("Score sheet"), animate, 0.92)
	_return_focus = g.screen.sheet_button
	var v: VBoxContainer = parts[0]
	var paper := Paper.new()
	paper.setup(g.f_bold, g.f_display)
	v.add_child(paper)
	paper.refresh(race, race.seats.map(func(s: Dictionary) -> String: return s["name"]) if g.on_pad else g.names(), 0)
	_say(v, "%s. %s" % [Words.rules_name(race.house), I18n.t("First to {points} wins.").format({"points": P.fmt(race.house["goal"])})], 16, P.CHALK)
	if g.on_pad:
		_told = null
		_key(v, I18n.t("Copy as text"), func() -> void:
			DisplayServer.clipboard_set(race.as_text(I18n.t("Farkle")))
			_tell(v, I18n.t("Copied. Paste it into a note or a message.")))
		_key(v, I18n.t("New sheet"), open_people)
	_close(parts[1])


func _tell(v: Control, text: String) -> void:
	if _told == null or not is_instance_valid(_told):
		_told = _say(v, "")
	_told.text = text


# ── the result ──────────────────────────────────────────────────────────────
func open_result(animate: bool = true) -> void:
	var m: RefCounted = g.game
	if not m.over():
		return
	var alone: bool = g.people_here() == 1
	var head: String = I18n.t("You win.") if alone and m.winner == 0 else I18n.t("%s wins.") % g.name_of(m.winner)
	var parts := _sheet("result", head, animate, 0.94)
	var v: VBoxContainer = parts[0]
	if m.traced:
		_account(v, m)
	else:
		_say(v, "  ".join(PackedStringArray(range(m.seats.size()).map(func(i: int) -> String: return "%s %s" % [g.name_of(i), P.fmt(m.seats[i]["score"])]))), 18)
	_key(parts[1], I18n.t("Play again"), g.new_match, "primary", 20).name = "PlayAgain"
	if alone and m.traced:
		var chair := 1
		for i in range(1, m.seats.size()):
			if m.luck[i] > m.luck[chair]:
				chair = i
		var b := _key(parts[1], I18n.t("Same match with the dice of %s") % g.name_of(chair), func() -> void: g.swap_dice(chair), "ivory", 17)
		b.name = "SwapDice"
	_close(parts[1])


## Was it the dice or the choices? One line for each player, then the dearest choice.
func _account(v: Control, m: RefCounted) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	v.add_child(grid)
	for text in ["", I18n.t("The dice"), I18n.t("Choices")]:
		_cell(grid, text, g.f_text, 16, P.CHALK)
	for i in m.seats.size():
		_cell(grid, "%s %s" % [g.name_of(i), P.fmt(m.seats[i]["score"])], g.f_bold, 18, P.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		_cell(grid, signed(m.luck[i]), g.f_display, 20, P.IVORY)
		_cell(grid, signed(-m.slips[i]), g.f_display, 20, P.IVORY)
	_say(v, I18n.t("The dice: points above or below an average turn. Choices: points given away against the best choice each time."), 16, P.CHALK)
	if m.final_from >= 0:
		_say(v, I18n.t("The last turn for the others is not in these numbers."), 16, P.CHALK)
	if m.worst.is_empty():
		if m.slips[0] < 30.0 and m.final_from < 0:
			_say(v, I18n.t("You gave away next to nothing."))
		return
	var w: Dictionary = m.worst
	_caps(v, I18n.t("Your costliest choice: {points}").format({"points": signed(-w["cost"])}))
	var row := _row(v, 7)
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for i in w["dice"].size():
		_die(row, w["dice"][i], 38, false, w["best_mask"] & (1 << i) != 0)
	_say(v, I18n.t("You: {choice}").format({"choice": _choice(w["banked"], w["total"], w["rest"])}))
	_say(v, I18n.t("Better: {choice}").format({"choice": _choice(w["best_bank"], w["best_total"], w["best_rest"])}))


func _choice(banked: bool, total: int, rest: int) -> String:
	return I18n.t("Bank %s") % P.fmt(total) if banked else I18n.t("hold {points} and roll {n}").format({"points": P.fmt(total), "n": rest})


func _cell(grid: Control, text: String, f: Font, px: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	var l := Look.label(grid, text, f, px, color, align, text != "" and px <= 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func signed(x: float) -> String:
	var n := roundi(x / 10.0) * 10
	return P.mark_ltr() + "+" + P.fmt(n) if n > 0 else P.fmt(n)


# ── fair dice ───────────────────────────────────────────────────────────────
func open_fair(animate: bool = true) -> void:
	var parts := _sheet("fair", I18n.t("Are the dice fair?"), animate, 0.92)
	var v: VBoxContainer = parts[0]
	_say(v, I18n.t("All dice of a match are fixed before the first roll, by chance alone. The computers never see them early and never get better ones. Counted here: every die since version 1.1, except in repeated matches."))
	for k in 2:
		_caps(v, I18n.t("Your dice") if k == 0 else I18n.t("The computers' dice"))
		var bars := Bars.new()
		bars.counts = g.records.faces[k]
		bars.font = g.f_bold
		bars.custom_minimum_size.y = 118
		bars.accessibility_name = ", ".join(PackedStringArray(range(6).map(func(i: int) -> String: return "%d: %d" % [i + 1, bars.counts[i]])))
		v.add_child(bars)
		_say(v, I18n.t("Farkles: {n}. The odds say {expected}.").format({"n": g.records.farkles[k], "expected": roundi(g.records.expected[k])}))
	_say(v, I18n.t("The line is where all six numbers would be equal. After a few hundred dice they come close to it."), 16, P.CHALK)
	_close(parts[1])


class Bars extends Control:
	const P = preload("res://scripts/palette.gd")
	const Display = preload("res://scripts/kit/display.gd")
	var counts: Array = []
	var font: Font

	func _draw() -> void:
		var total := 0
		for c in counts:
			total += c
		var most := maxf(1.0, maxf(float(counts.max()), total / 6.0) * 1.12)
		var px := int(16 * (1.15 if Display.large_text else 1.0))
		var low := size.y - px - 8.0
		var high := low - px - 8.0
		var w := size.x / 6.0
		for i in 6:
			var h: float = high * counts[i] / most
			draw_rect(Rect2(w * i + 7, low - h, w - 14, h), P.IVORY)
			draw_string(font, Vector2(w * i, size.y - 3), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, w, px, P.BRASS)
			draw_string(font, Vector2(w * i, low - h - 5), P.fmt(counts[i]), HORIZONTAL_ALIGNMENT_CENTER, w, px, P.IVORY)
		if total > 0:
			var y := low - high * (total / 6.0) / most
			draw_dashed_line(Vector2(0, y), Vector2(size.x, y), P.RED.lightened(0.35), 2.0, 6.0)


# ── help ────────────────────────────────────────────────────────────────────
func open_help(animate: bool = true) -> void:
	var parts := _sheet("help", I18n.t("How to play"), animate, 0.94)
	_return_focus = g.screen.help_button
	var v: VBoxContainer = parts[0]
	var house: Dictionary = g.pad.house if g.on_pad else g.game.house
	_step(v, [[5, false], [2, false]], I18n.t("Roll six dice."))
	_step(v, [[1, true], [5, true]], I18n.t("Set aside dice that score, at least one each time."))
	_step(v, [[6, false], [3, false]], I18n.t("Roll the rest for more, or bank. A roll without a score is a farkle: the points of this turn are gone."))
	_say(v, I18n.t("When all six have scored, you roll six again."))
	_caps(v, "%s: %s" % [I18n.t("What scores"), Words.rules_name(house)])
	for row in [[[1]], [[5]], [[1, 1, 1]], [[2, 2, 2]], [[6, 6, 6]], [[4, 4, 4, 4]], [[4, 4, 4, 4, 4]], [[4, 4, 4, 4, 4, 4]], [[1, 2, 3, 4, 5, 6]], [[2, 2, 3, 3, 6, 6]], [[2, 2, 2, 3, 3, 3]], [[2, 2, 2, 2, 3, 3]]]:
		var points := R.score(row[0], house)
		if points == 0:
			continue
		var line := _row(v, 3)
		line.add_to_group("help_score")
		for d in row[0]:
			_die(line, d, 30)
		var l := Look.label(line, P.fmt(points), g.f_display, 20, P.IVORY, HORIZONTAL_ALIGNMENT_RIGHT, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caps(v, I18n.t("On the table"))
	_mark_row(v, func(c: Control) -> void: _die(c, 5, 38, true), I18n.t("Raised with a brass ring: you keep this die"))
	_mark_row(v, func(c: Control) -> void: _die(c, 1, 38, false, true), I18n.t("Yellow ring with a pointer: the hint keeps this die"))
	_mark_row(v, func(c: Control) -> void: _die(c, 3, 38).dull = true, I18n.t("Dark die: it does not score"))
	_mark_row(v, func(c: Control) -> void: _sign(c, "bulb"), I18n.t("Light bulb: the best choice and why. It never plays for you"))
	_mark_row(v, func(c: Control) -> void: _sign(c, "undo"), I18n.t("Arrow on the score pad: takes back one step"))
	_mark_row(v, func(c: Control) -> void: _line(c), I18n.t("A dash on the paper: a farkle"))
	_key(v, I18n.t("House rules"), func() -> void: _to_rules("help"))
	_close(parts[1])


func _step(v: Control, art: Array, text: String) -> void:
	var row := _row(v, 5)
	for d in art:
		_die(row, d[0], 42, d[1])
	var l := _say(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _mark_row(v: Control, draw: Callable, text: String) -> void:
	var row := _row(v, 12)
	row.add_to_group("help_key")
	row.accessibility_name = text
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(54, 54)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(c)
	draw.call(c)
	var l := _say(row, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _sign(c: Control, kind: String) -> void:
	var s: Control = Signs.new()
	s.kind = kind
	s.ink = P.IVORY
	s.custom_minimum_size = Vector2(50, 50)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(s)


func _line(c: Control) -> void:
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", Look.box(P.PAPER, 4, CLEAR, 0, CLEAR, 0, Vector2.ZERO, Vector4(13, 3, 13, 3)))
	c.add_child(paper)
	Look.label(paper, "\u2014", g.f_display, 20, P.RED, HORIZONTAL_ALIGNMENT_CENTER, false)


# ── language ────────────────────────────────────────────────────────────────
func open_language(animate: bool = true) -> void:
	g.font_fallbacks(true)
	var parts := _sheet("language", I18n.t("Language"), animate, 0.92)
	var v: VBoxContainer = parts[0]
	for p in [["", I18n.t("as on the phone")]] + I18n.offered():
		var b := _key(v, p[1], func() -> void:
			close_all()
			g.set_language(p[0])
			g.relocalize(), "primary" if g.lang == p[0] else "plain")
		b.accessibility_description = I18n.t("chosen") if g.lang == p[0] else ""
		b.set_meta("own_name", true)
	_close(parts[1])


# ── backup ──────────────────────────────────────────────────────────────────
func open_backup(animate: bool = true) -> void:
	var parts := _sheet("backup", I18n.t("Backup"), animate)
	var v: VBoxContainer = parts[0]
	_say(v, I18n.t("Your match, score pad, rules and records as one piece of text. Keep it in a note or send it to your new phone."))
	_key(v, I18n.t("Copy the backup"), func() -> void:
		DisplayServer.clipboard_set(Records.backup(g.snapshot()))
		_tell(v, I18n.t("Copied. Paste it into a note or a message."))).name = "CopyBackup"
	_say(v, I18n.t("To bring it back, copy that text first. What is on this phone is then replaced."))
	_key(v, I18n.t("Restore from the clipboard"), func() -> void:
		var fine: bool = g.restore(DisplayServer.clipboard_get())
		if fine:
			# A backup in another language has rebuilt the screen and its sheets.
			g.sheets.open_backup(false)
			g.sheets._tell(g.sheet_layer.find_child("CopyBackup", true, false).get_parent(), I18n.t("Everything is back."))
		else:
			_tell(v, I18n.t("There is no backup of this game in the clipboard. Nothing was changed."))).name = "RestoreBackup"
	_close(parts[1])


func sheet_has(node_name: String) -> bool:
	return g.sheet_layer.find_child(node_name, true, false) != null
