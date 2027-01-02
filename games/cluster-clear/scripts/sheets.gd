extends RefCounted
## The sheets laid over a screen: help, settings, language, one shore, the end of a tray and
## "this tray cannot be emptied from here".

const P = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Rules = preload("res://scripts/rules.gd")
const Levels = preload("res://scripts/levels.gd")
const Solver = preload("res://scripts/solver.gd")
const TrayView = preload("res://scripts/tray_view.gd")
const PieceIcon = preload("res://scripts/piece_icon.gd")
const JarView = preload("res://scripts/jar_view.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

## Sheets that are left by choosing one of their own buttons, not by "Close".
const CHOICES := ["end", "stuck"]


## A full-screen layer: a dimmed beach and a card with the sheet's content in a scroll.
static func make(kind: String, app) -> Control:
	var layer := Control.new()
	layer.name = "Sheet_" + kind
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(P.INK, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(margin)
	var card := PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", Look.box(P.SHEET, 20, P.DRIFT_EDGE, 1,
		Color(0, 0, 0, 0.25), 12, Vector2(0, 5), Vector4(16, 14, 16, 14)))
	if kind in CHOICES:
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	if kind in CHOICES:
		column.add_child(body)
	else:
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		column.add_child(scroll)
	match kind:
		"help":
			_help(body, app)
		"settings":
			_settings(body, app)
		"language":
			_language(body, app)
		"shore":
			_shore(body, app)
		"end":
			_end(body, app)
		"stuck":
			_stuck(body, app)
	if not kind in CHOICES:
		var close := Ui.button(column, I18n.t("Close"), "primary")
		close.name = "CloseButton"
		close.pressed.connect(func() -> void:
			app.close_sheet()
			app._refresh())
	return layer


# --- help ---------------------------------------------------------------------------------------

static func _help(body: VBoxContainer, app) -> void:
	Ui.heading(body, I18n.t("How to play"))
	_step(body, I18n.t("1. Tap pieces of one kind that touch, side by side or one on top of the other."),
		[[0, 1], [2, 1], [2, 0]], [Vector2i(0, 1), Vector2i(1, 1)])
	_step(body, I18n.t("2. Tap them again. The glass above falls and empty columns close up."),
		[[0], [2], [2, 0]], [])
	Ui.label(body, I18n.t("3. Empty the tray. Every tray was built so that it can be done."), 18, P.INK, null,
		HORIZONTAL_ALIGNMENT_LEFT)
	var full: Array[int] = []
	for i in 30:
		full.append((i * 7 / 3) % 3)
	_jar(body, full, 30)
	Ui.label(body, I18n.t("Bigger groups are worth more: {size} pieces give {points} points.").format(
		{"size": 6, "points": Rules.points(6)}), 17, P.INK_SOFT)
	if app.why != "":
		Ui.heading(body, I18n.t("Why that tap?"), 20)
		var why := Ui.label(body, app.why, 18)
		why.name = "Why"
	Ui.heading(body, I18n.t("The pieces"), 20)
	var key := GridContainer.new()
	key.name = "Key"
	key.columns = 2
	key.add_theme_constant_override("h_separation", 12)
	key.add_theme_constant_override("v_separation", 8)
	body.add_child(key)
	var names: Array[String] = app.KIND_NAMES
	for kind in Rules.KINDS:
		_key_row(key, PieceIcon.new(kind), I18n.t(names[kind]))
	_key_row(key, PieceIcon.new(0, true), I18n.t("The last of its kind: it cannot be collected."))
	Ui.label(body, I18n.t("Show a way rings a tap after which the tray can still be emptied. Take back goes as far as the start."), 17, P.INK_SOFT)


static func _step(body: VBoxContainer, text: String, tray: Array, chosen: Array) -> void:
	Ui.label(body, text, 18, P.INK, null, HORIZONTAL_ALIGNMENT_LEFT)
	var picture := TrayView.new()
	picture.custom_minimum_size = Vector2(0, 88)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.focus_mode = Control.FOCUS_NONE
	body.add_child(picture)
	picture.show_tray(tray, 3, 2)
	var lit: Array[Vector2i] = []
	for cell in chosen:
		lit.append(cell)
	picture.chosen = lit


static func _jar(body: VBoxContainer, kinds: Array[int], room: int) -> void:
	var jar := JarView.new()
	jar.custom_minimum_size = Vector2(76, 92)
	jar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(jar)
	jar.fill(kinds, room)


static func _key_row(grid: GridContainer, icon: Control, text: String) -> void:
	grid.add_child(icon)
	var label := Ui.label(grid, text, 17, P.INK, null, HORIZONTAL_ALIGNMENT_LEFT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# --- settings and language ------------------------------------------------------------------------

static func _settings(body: VBoxContainer, app) -> void:
	Ui.heading(body, I18n.t("Settings"))
	var two := Ui.switch(body, I18n.t("Two taps to collect"), app.state.two_taps)
	two.name = "TwoTaps"
	two.toggled.connect(func(on: bool) -> void:
		app.state.two_taps = on
		app.state.save())
	var sound := Ui.switch(body, I18n.t("Sound"), Feedback.sound_on)
	sound.name = "SoundSwitch"
	sound.toggled.connect(Feedback.set_sound)
	var buzz := Ui.switch(body, I18n.t("Vibration"), Feedback.haptics_on)
	buzz.name = "VibrationSwitch"
	buzz.toggled.connect(Feedback.set_haptics)
	var motion := Ui.switch(body, I18n.t("Reduce motion"), app.state.reduce_motion)
	motion.name = "ReduceMotion"
	motion.toggled.connect(func(on: bool) -> void:
		app.state.reduce_motion = on
		app.state.save()
		if is_instance_valid(app.tray_view):
			app.tray_view.reduce_motion = on)
	var large := Ui.switch(body, I18n.t("Larger text"), Display.large_text)
	large.name = "LargerText"
	large.toggled.connect(func(on: bool) -> void:
		Display.set_large_text(on)
		app._refresh())
	var contrast := Ui.switch(body, I18n.t("High contrast"), Display.high_contrast)
	contrast.name = "HighContrast"
	contrast.toggled.connect(func(on: bool) -> void:
		Display.set_high_contrast(on)
		app._refresh())
	var language := Ui.button(body, I18n.t("Language"), "plain")
	language.name = "LanguageButton"
	language.pressed.connect(app.open_sheet.bind("language"))
	if app.state.has_tray() and app.screen == "play":
		var again := Ui.button(body, I18n.t("Start this tray again"), "plain")
		again.name = "AgainButton"
		again.disabled = not app.state.can_take_back()
		again.pressed.connect(app.start_again)
	var share: BaseButton = Telemetry.switch_in(body)
	if share != null:
		Ui.dress_switch(share)
		share.add_theme_font_override("font", P.text_font())
		share.add_theme_font_size_override("font_size", 19)
	var privacy: Button = Telemetry.privacy_link_in(body)
	if privacy != null:
		Ui.dress(privacy, "plain")
		privacy.custom_minimum_size.y = Ui.TOUCH
		privacy.add_theme_font_size_override("font_size", 18)


static func _language(body: VBoxContainer, app) -> void:
	Ui.heading(body, I18n.t("Language"))
	P.relink_fonts(true)
	var device := Ui.button(body, I18n.t("Device language"), "primary" if app.state.lang == "" else "plain")
	device.name = "Lang_device"
	device.pressed.connect(app.set_language.bind(""))
	var loaded := TranslationServer.get_loaded_locales()
	for entry in I18n.LANGS:
		if not entry[0] in loaded and entry[0] != "en":
			continue
		var choice := Ui.button(body, entry[1], "primary" if app.state.lang == entry[0] else "plain")
		choice.name = "Lang_" + entry[0]
		choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		choice.pressed.connect(app.set_language.bind(entry[0]))


# --- one shore, the end of a tray, stuck -----------------------------------------------------------

static func _shore(body: VBoxContainer, app) -> void:
	var shore: int = app.shore_open
	Ui.heading(body, I18n.t("Shore {n}").format({"n": shore + 1}))
	var spec: Array = Levels.SHORES[shore]
	Ui.label(body, I18n.t("{columns} × {rows} pieces of {kinds} kinds").format(
		{"columns": spec[0], "rows": spec[1], "kinds": spec[2]}), 17, P.INK_SOFT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for i in Levels.PER_SHORE:
		var n := shore * Levels.PER_SHORE + i + 1
		var done: bool = app.state.cleared.has("n%d" % n)
		var text := I18n.t("Tray {n}").format({"n": n})
		if done:
			text = "✓ " + text
		var tile := Ui.button(grid, text, "primary" if done else "plain")
		tile.name = "Tray%d" % n
		tile.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if app.state.best.has("n%d" % n):
			tile.text += "\n" + I18n.t("Best {score}").format({"score": app.state.best["n%d" % n]})
		if done:
			tile.accessibility_name = I18n.t("Tray {n}").format({"n": n}) + ", " + I18n.t("Emptied")
		tile.pressed.connect(app.open_tray.bind(n))


static func _end(body: VBoxContainer, app) -> void:
	var state = app.state
	var emptied: bool = state.emptied()
	var left := Rules.pieces(state.board)
	var title := I18n.t("Tray emptied!") if emptied else I18n.t("Pieces left: {left}").format({"left": left})
	Ui.heading(body, title, 30).name = "EndTitle"
	if emptied:
		_jar(body, app.jar_contents(), Rules.pieces(state.start))
	if not emptied:
		Ui.label(body, I18n.t("No two of the same kind touch any more."), 18, P.INK_SOFT)
	Ui.label(body, I18n.t("Score {score} · best {best}").format(
		{"score": state.score, "best": state.best.get(state.key(), state.score)}), 20)
	if state.cleared_count() == Levels.COUNT:
		Ui.label(body, I18n.t("{count} of {all} trays emptied").format(
			{"count": Levels.COUNT, "all": Levels.COUNT}), 18)
	if emptied:
		if state.mode == "shore":
			var next := Ui.button(body, I18n.t("Next tray"), "primary", 22)
			next.name = "NextButton"
			next.pressed.connect(app.next_tray)
		elif state.day == app.today():
			Ui.label(body, I18n.t("A new tray of the day comes tomorrow."), 17, P.INK_SOFT)
		else:
			var fresh_day := Ui.button(body, I18n.t("Today's tray"), "primary", 22)
			fresh_day.name = "TodayFromEnd"
			fresh_day.pressed.connect(app.open_today)
	else:
		var back := Ui.button(body, I18n.t("Take back"), "primary", 22)
		back.name = "EndTakeBack"
		back.pressed.connect(app.take_back)
		var way := Ui.button(body, I18n.t("Back to a way that works"), "plain")
		way.name = "EndBackToWay"
		way.pressed.connect(app.back_to_way)
	var again := Ui.button(body, I18n.t("Start this tray again"), "plain")
	again.name = "EndAgain"
	again.pressed.connect(app.start_again)
	var all := Ui.button(body, I18n.t("All trays"), "plain")
	all.name = "EndAll"
	all.pressed.connect(app.show_home)


static func _stuck(body: VBoxContainer, app) -> void:
	var count: int = app.state.taps_back_to_way()
	var title := I18n.t("This tray cannot be emptied from here.")
	if app.stuck_answer == Solver.UNKNOWN:
		title = I18n.t("I cannot tell from here whether the tray can still be emptied.")
	Ui.heading(body, title, 22).name = "StuckTitle"
	var back := Ui.button(body, I18n.t("Back to a way that works (taps: {count})").format({"count": count}), "primary")
	back.name = "BackToWayButton"
	back.pressed.connect(app.back_to_way)
	back.visible = count > 0
	var keep := Ui.button(body, I18n.t("Keep playing"), "plain")
	keep.name = "KeepButton"
	keep.pressed.connect(func() -> void:
		app.close_sheet()
		app._refresh())
