extends Control
## The game's one scene: the play screen, the shores (home) and the sheets laid over them.
## What happens to a tray is in state.gd and rules.gd; this file shows it and takes taps.

const State = preload("res://scripts/state.gd")
const Rules = preload("res://scripts/rules.gd")
const Levels = preload("res://scripts/levels.gd")
const Solver = preload("res://scripts/solver.gd")
const P = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")
const I18n = preload("res://scripts/i18n.gd")
const TrayView = preload("res://scripts/tray_view.gd")
const JarView = preload("res://scripts/jar_view.gd")
const RoundButton = preload("res://scripts/round_button.gd")
const ShoreButton = preload("res://scripts/shore_button.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1
const END_WAIT := 0.8
const REVIEW_WAIT := 1.6
## Seconds a warning must have been on screen before a second tap takes the group anyway.
const WARNED_WAIT := 0.6
const STATUS_SIZES: Array[int] = [18, 17, 16]

#i18n>
const KIND_NAMES: Array[String] = ["Aqua", "Amber", "Green", "Blue", "Rose"]
#<i18n

var state := State.new()
var review: ReviewBridge = ReviewBridge.new()
var quit_app: Callable
var date_now: Callable
## Seconds during which presses are dropped after a screen or a sheet changes.
var shield_s := 0.3
var end_wait_s := END_WAIT
var warned_wait_s := WARNED_WAIT

var screen := ""
var sheet_kind := ""
var sheet: Control
var shore_open := 0
var stuck_answer := Solver.NO
## The group the player has tapped once.
var chosen: Array[Vector2i] = []
## The group "Show a way" (or the first lesson) rings.
var way_cells: Array[Vector2i] = []
var note := ""
var note_warn := false
## Why the last shown tap was shown, for the help sheet.
var why := ""

var tray_view: TrayView
var jar_view: JarView
var status_label: Label
var _status_box: Control
## The status line is the "+points" of the tap just made.
var note_gain := false
var _warned_at := -10000
var title_label: Label
var back_button: Button
var way_button: Button

var _page: VBoxContainer
var _frame: Control
var _overlay: Control
var _shield: Control
var _shield_left := 0.0
var _end_wait := -1.0
var _review_wait := -1.0
var _back_frame := -10


func _ready() -> void:
	quit_app = get_tree().quit
	date_now = Time.get_date_dict_from_system
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Display.load_settings()
	Feedback.load_settings()
	state.load_file()
	_apply_language()
	review.load_state()
	_build_frame()
	get_viewport().size_changed.connect(_inset)
	if not state.has_tray():
		state.open_number(state.number)
		state.save()
		_track("level_start", {"level": state.number})
	show_play()
	# Applies the saved Larger text and High contrast now, to controls added later, and again
	# whenever a switch in Settings changes.
	Display.watch(self)
	if state.over():
		open_sheet("end")


func _build_frame() -> void:
	var beach := ColorRect.new()
	beach.name = "Beach"
	beach.color = P.SAND
	beach.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	beach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(beach)
	_frame = Control.new()
	_frame.name = "Frame"
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 10)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	_frame.add_child(margin)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 8)
	margin.add_child(_page)
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_overlay)
	_shield = Control.new()
	_shield.name = "Shield"
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_shield.visible = false
	add_child(_shield)
	_inset.call_deferred()


func _inset() -> void:
	SafeArea.apply(_frame)


# --- language ---------------------------------------------------------------------------------

func _apply_language() -> void:
	I18n.apply(state.lang)
	# A language without a table, or whose letters this device cannot draw, shows English;
	# the saved choice stays.
	if not TranslationServer.get_locale() in TranslationServer.get_loaded_locales() or not P.relink_fonts():
		TranslationServer.set_locale("en")
		P.relink_fonts()


func set_language(lang: String) -> void:
	state.lang = lang
	state.save()
	why = ""
	_apply_language()
	var open := sheet_kind
	close_sheet()
	if screen == "home":
		show_home()
	else:
		show_play()
	if open != "":
		open_sheet(open)


# --- the play screen ----------------------------------------------------------------------------

func show_play() -> void:
	screen = "play"
	_quiet()
	_clear_page()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_page.add_child(top)
	var shore := RoundButton.new("shore")
	shore.name = "ShoreButton"
	shore.accessibility_name = I18n.t("All trays")
	shore.pressed.connect(show_home)
	top.add_child(shore)
	title_label = Ui.heading(top, tray_title(), 23)
	title_label.name = "Title"
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_buttons(top)
	# A box of fixed height, so that a longer line of news never moves the tray under a finger.
	_status_box = Control.new()
	_status_box.name = "StatusBox"
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_status_box)
	status_label = Ui.label(_status_box, "", STATUS_SIZES[0])
	status_label.name = "Status"
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tray_view = TrayView.new()
	tray_view.name = "Tray"
	tray_view.reduce_motion = state.reduce_motion
	tray_view.tapped.connect(_on_tapped)
	_page.add_child(tray_view)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_page.add_child(foot)
	jar_view = JarView.new()
	jar_view.name = "Jar"
	foot.add_child(jar_view)
	var actions := VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(actions)
	way_button = Ui.button(actions, I18n.t("Show a way"), "primary")
	way_button.name = "WayButton"
	way_button.pressed.connect(show_way)
	back_button = Ui.button(actions, I18n.t("Take back"), "plain")
	back_button.name = "TakeBackButton"
	back_button.pressed.connect(take_back)
	tray_view.show_tray(state.board, tray_columns(), tray_rows())
	_refresh()
	hush()


func _header_buttons(top: HBoxContainer) -> void:
	var help := RoundButton.new("help")
	help.name = "HelpButton"
	help.accessibility_name = I18n.t("Help")
	help.pressed.connect(open_sheet.bind("help"))
	top.add_child(help)
	var gear := RoundButton.new("settings")
	gear.name = "SettingsButton"
	gear.accessibility_name = I18n.t("Settings")
	gear.pressed.connect(open_sheet.bind("settings"))
	top.add_child(gear)


func tray_title() -> String:
	if state.mode == "day":
		return I18n.t("Today's tray") if state.day == today() else state.day
	return I18n.t("Tray {n}").format({"n": state.number})


func today() -> String:
	return Levels.day_text(date_now.call())


func tray_columns() -> int:
	return maxi(state.start.size(), 1)


func tray_rows() -> int:
	var rows := 1
	for column in state.start:
		rows = maxi(rows, (column as Array).size())
	return rows


## The kinds of the pieces taken so far, in the order taken: what is in the jar.
func jar_contents() -> Array[int]:
	var out: Array[int] = []
	for i in state.history.size():
		var before := Rules.counts(state.history[i][0])
		var after := Rules.counts(state.history[i + 1][0] if i + 1 < state.history.size() else state.board)
		var taken := 0
		for kind in Rules.KINDS:
			taken += before[kind] - after[kind]
		if taken < 0:
			out.clear()  # the tray was dealt again
			continue
		for kind in Rules.KINDS:
			for _n in before[kind] - after[kind]:
				out.append(kind)
	return out


func _teaching() -> bool:
	return not state.coach_done and state.mode == "shore" and state.number == 1 and not state.over()


## Status line, jar, ringed groups and the two buttons. The tray itself is not redrawn from
## the saved board here, so that pieces that are falling keep falling.
func _refresh() -> void:
	if screen != "play" or not is_instance_valid(tray_view):
		return
	var text := note
	var warn := note_warn
	var ringed := way_cells
	# The lesson never hides a warning or an answer to the tap just made.
	if _teaching() and not warn:
		if state.history.is_empty():
			if not chosen.is_empty():
				text = I18n.t("2 of 3. Tap the lit pieces again to collect them.")
			else:
				if text == "":
					text = I18n.t("1 of 3. Tap a piece that touches another like it.")
				if ringed.is_empty() and not state.way.is_empty():
					ringed = state.group_at(state.way[0])
		elif chosen.is_empty() and (text == "" or note_gain):
			text = I18n.t("3 of 3. Now empty the whole tray. It can be done.")
	if text == "":
		text = I18n.t("Pieces: {left} · score: {score}").format({"left": Rules.pieces(state.board), "score": state.score})
		warn = false
	title_label.text = tray_title()
	_set_status(text, warn)
	tray_view.chosen = chosen
	tray_view.shown_way = ringed
	tray_view.accessibility_name = I18n.t("Tray of sea glass")
	tray_view.accessibility_description = _describe_tray()
	tray_view.queue_redraw()
	jar_view.fill(jar_contents(), Rules.pieces(state.start))
	jar_view.accessibility_name = I18n.t("Pieces in the jar: {count}").format({"count": jar_view.inside.size()})
	back_button.disabled = not state.can_take_back()
	way_button.disabled = state.over()


## Writes the news in the largest size that fits the two lines kept for it. With Larger text
## a smaller starting size is allowed too: a quarter larger, it is still over 16 points.
func _set_status(text: String, warn: bool) -> void:
	var font := P.text_font()
	var scale := Display.LARGE_SCALE if Display.large_text else 1.0
	var height := ceilf(font.get_height(int(round(STATUS_SIZES[0] * scale))) * 2.0) + 2.0
	_status_box.custom_minimum_size.y = height
	var width := maxf(get_viewport_rect().size.x - 20.0, 100.0)
	var sizes: Array[int] = STATUS_SIZES.duplicate()
	if Display.large_text:
		sizes.append(14)
	var base: int = sizes[sizes.size() - 1]
	for size_here in sizes:
		var shown := int(round(size_here * scale))
		if font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, shown).y <= height - 2.0:
			base = size_here
			break
	status_label.text = text
	# The kit scales from this number when Larger text is on.
	status_label.set_meta(&"_display_px", base)
	status_label.add_theme_font_size_override("font_size", int(round(base * scale)))
	if status_label.has_meta(&"_display_colors"):
		status_label.remove_meta(&"_display_colors")
	status_label.add_theme_color_override("font_color", P.WARN if warn else P.INK)
	if Display.high_contrast:
		Display._apply_contrast(status_label)


func _describe_tray() -> String:
	var parts: Array[String] = []
	var n := Rules.counts(state.board)
	for kind in Rules.KINDS:
		if n[kind] > 0:
			parts.append("%s %d" % [I18n.t(KIND_NAMES[kind]), n[kind]])
	return ", ".join(parts)


func _quiet() -> void:
	chosen = []
	way_cells = []
	note = ""
	note_warn = false
	note_gain = false


func _on_tapped(cell: Vector2i) -> void:
	if sheet != null or _end_wait >= 0.0:
		return
	if state.over():
		open_sheet("end")
		return
	if Rules.kind_at(state.board, cell) < 0:
		_quiet()
		_refresh()
		return
	var group := state.group_at(cell)
	if group.size() < 2:
		_quiet()
		note = I18n.t("A piece needs a neighbour of its kind.")
		Feedback.play("error", self)
		_refresh()
		return
	if chosen.has(cell):
		# A double tap does not run over a warning before it can be read.
		if note_warn and Time.get_ticks_msec() - _warned_at < int(warned_wait_s * 1000.0):
			return
	elif state.two_taps or _would_strand(group):
		# A tap that would leave a piece alone waits for a second one, also with one tap to collect.
		_quiet()
		chosen = group
		_say_choice(group)
		_warned_at = Time.get_ticks_msec()
		Feedback.play("tap", self)
		_refresh()
		return
	_collect(cell)


## True when taking `group` would leave some kind with one piece that had more.
func _would_strand(group: Array[Vector2i]) -> bool:
	var before := Rules.alone(state.board)
	for kind in Rules.alone(Rules.take(state.board, group)):
		if not before.has(kind):
			return true
	return false


## What the chosen group is worth, or what taking it would spoil.
func _say_choice(group: Array[Vector2i]) -> void:
	var kind := Rules.kind_at(state.board, group[0])
	var after := Rules.take(state.board, group)
	var before := Rules.alone(state.board)
	var lonely: Array[int] = []
	for other in Rules.alone(after):
		if not before.has(other):
			lonely.append(other)
	var values := {"kind": I18n.t(KIND_NAMES[kind]), "count": group.size(), "points": Rules.points(group.size())}
	if lonely.is_empty():
		note = I18n.t("{kind} × {count}: {points} points. Tap again to collect.").format(values)
		note_warn = false
	else:
		values["other"] = I18n.t(KIND_NAMES[lonely[0]])
		note = I18n.t("{kind} × {count} would leave one {other} piece alone for good.").format(values)
		note_warn = true


func _collect(cell: Vector2i) -> void:
	var before := Rules.copy(state.board)
	var result := state.collect(cell)
	if result.is_empty():
		return
	_quiet()
	why = ""
	if not state.coach_done and state.history.size() >= 2:
		state.coach_done = true
		_track("tutorial_complete", {})
	state.save()
	note = I18n.t("+{points} · pieces left: {left}").format(
		{"points": result["points"] + result["bonus"], "left": Rules.pieces(state.board)})
	note_gain = true
	tray_view.let_fall(before, result["cells"], state.board)
	if result["emptied"]:
		Feedback.play("solve", self)
	elif (result["cells"] as Array).size() >= 6:
		Feedback.play("chime", self)
	else:
		Feedback.play("place", self)
	_refresh()
	if result["over"]:
		_finish(result["emptied"], result["news"])


func _finish(emptied: bool, news: bool) -> void:
	# Taking the last tap back and doing it again is not a second finished tray.
	if news:
		var props := {"level": state.number, "result": "win" if emptied else "fail"}
		_track("level_complete", props)
		if state.mode == "day":
			_track("daily_complete", {"result": props["result"]})
		review.record_completion(maxi(state.finished, review.completions() + 1))
	if end_wait_s <= 0.0:
		open_sheet("end")
	else:
		_end_wait = end_wait_s


# --- the buttons ----------------------------------------------------------------------------------

func take_back() -> void:
	if not state.take_back():
		return
	state.save()
	_end_wait = -1.0
	_quiet()
	why = ""
	close_sheet()
	tray_view.show_tray(state.board, tray_columns(), tray_rows())
	Feedback.play("page", self)
	_refresh()


func show_way() -> void:
	if state.over() or _end_wait >= 0.0:
		return
	var found := state.show_way()
	_track("hint_used", {"level": state.number})
	_quiet()
	if found["answer"] == Solver.YES:
		way_cells = state.group_at(found["cell"])
		note = I18n.t("Ringed: after that tap the tray can still be emptied.")
		why = I18n.t("This is the next tap of the way the tray was built.") if found["known"] \
			else I18n.t("I searched from your tray: this tap leads to an empty one.")
		Feedback.play("chime", self)
	else:
		stuck_answer = found["answer"]
		why = ""
		open_sheet("stuck")
	_refresh()


## Takes back as many taps as it needs to stand on a way that empties the tray.
func back_to_way() -> void:
	var count := state.taps_back_to_way()
	for _i in count:
		state.take_back()
	state.save()
	_end_wait = -1.0
	_quiet()
	close_sheet()
	tray_view.show_tray(state.board, tray_columns(), tray_rows())
	note = I18n.t("You are on a way that empties the tray again.")
	_refresh()


func start_again() -> void:
	state.restart()
	state.save()
	_end_wait = -1.0
	_quiet()
	why = ""
	close_sheet()
	_track("level_start", {"level": state.number})
	show_play()


func open_tray(n: int) -> void:
	if not state.open_number(n):
		return
	_enter_tray()


func open_today() -> void:
	if not state.open_day(today()):
		return
	_enter_tray()


func next_tray() -> void:
	var n := state.next_open_number()
	if state.mode == "shore" and n == state.number:
		n = n % Levels.COUNT + 1
	open_tray(n)


func _enter_tray() -> void:
	state.save()
	_end_wait = -1.0
	_quiet()
	why = ""
	close_sheet()
	_track("level_start", {"level": state.number})
	show_play()
	if state.over():
		open_sheet("end")


# --- home: the shores -----------------------------------------------------------------------------

func show_home() -> void:
	screen = "home"
	_end_wait = -1.0
	_quiet()
	_clear_page()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_page.add_child(top)
	var name_label := Ui.heading(top, "Cluster Clear", 26)
	name_label.name = "GameName"
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_buttons(top)
	var scroll := ScrollContainer.new()
	scroll.name = "Shores"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	Ui.label(body, I18n.t("Sea glass into the jar. Every tray can be emptied."), 18, P.INK_SOFT)
	var resume := ""
	if state.has_tray() and not state.over():
		if state.mode == "day" and state.day == today():
			resume = I18n.t("Continue today's tray")
		else:
			resume = I18n.t("Continue tray {n}").format({"n": state.day if state.mode == "day" else str(state.number)})
	else:
		resume = I18n.t("Tray {n}").format({"n": state.next_open_number()})
	var go := Ui.button(body, resume, "primary", 22)
	go.name = "ContinueButton"
	go.custom_minimum_size.y = 58
	go.pressed.connect(_continue)
	var daily := Ui.button(body, I18n.t("Today's tray"), "plain")
	daily.name = "TodayButton"
	if state.cleared.has("d" + today()):
		daily.text = I18n.t("Today's tray: emptied")
	daily.pressed.connect(open_today)
	Ui.label(body, I18n.t("{count} of {all} trays emptied").format(
		{"count": state.cleared_count(), "all": Levels.COUNT}), 17, P.INK_SOFT)
	var grid := GridContainer.new()
	grid.name = "ShoreGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for i in Levels.SHORES.size():
		var shore := ShoreButton.new()
		shore.name = "Shore%d" % (i + 1)
		shore.shore = i
		shore.done = state.cleared_on_shore(i)
		shore.text = "%d–%d\n%d / %d" % [i * Levels.PER_SHORE + 1, (i + 1) * Levels.PER_SHORE, shore.done, Levels.PER_SHORE]
		shore.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		shore.accessibility_name = I18n.t("Shore {n}").format({"n": i + 1}) + ", " + I18n.t("{count} of {all} trays emptied").format(
			{"count": shore.done, "all": Levels.PER_SHORE})
		shore.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		shore.add_theme_font_override("font", P.bold_font())
		shore.add_theme_font_size_override("font_size", 18)
		shore.pressed.connect(_open_shore.bind(i))
		grid.add_child(shore)
	hush()


func _continue() -> void:
	if state.has_tray() and not state.over():
		show_play()
	else:
		open_tray(state.next_open_number())


func _open_shore(shore: int) -> void:
	shore_open = shore
	open_sheet("shore")


# --- sheets -------------------------------------------------------------------------------------

func open_sheet(kind: String) -> void:
	_drop_sheet()
	sheet_kind = kind
	sheet = Sheets.make(kind, self)
	_overlay.add_child(sheet)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_review_wait = REVIEW_WAIT if kind == "end" else -1.0
	hush()


func close_sheet() -> void:
	if sheet == null:
		return
	_drop_sheet()
	sheet_kind = ""
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_review_wait = -1.0
	hush()


func _drop_sheet() -> void:
	if sheet != null:
		_overlay.remove_child(sheet)
		sheet.queue_free()
		sheet = null


func _clear_page() -> void:
	close_sheet()
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()


# --- time, presses, leaving -----------------------------------------------------------------------

## Presses are dropped for a moment, so that the second half of a double tap does nothing.
func hush(seconds: float = shield_s) -> void:
	if _shield == null or seconds <= 0.0:
		return
	_shield_left = maxf(_shield_left, seconds)
	_shield.visible = true


func _process(delta: float) -> void:
	if _shield_left > 0.0:
		_shield_left -= delta
		if _shield_left <= 0.0:
			_shield.visible = false
	if _end_wait >= 0.0:
		_end_wait -= delta
		if _end_wait < 0.0 and screen == "play":
			if sheet == null:
				open_sheet("end")
			else:
				_end_wait = 0.0  # after the sheet the player opened is closed
	if _review_wait >= 0.0:
		_review_wait -= delta
		if _review_wait < 0.0 and sheet_kind == "end":
			review.maybe_request_review(RELEASE, true)


func go_back() -> void:
	if sheet_kind == "end":
		show_home()
	elif sheet != null:
		close_sheet()
		_refresh()
	elif screen == "play":
		show_home()
	else:
		state.save()
		quit_app.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		var again := Engine.get_process_frames() - _back_frame <= 1
		_back_frame = Engine.get_process_frames()
		if not again:
			go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func _track(event: String, props: Dictionary) -> void:
	var t := get_node_or_null("/root/FoundryTelemetry")
	if t != null:
		t.track(event, props)


# --- captures and tests ---------------------------------------------------------------------------

## Puts the game in a named state for tools/qa_shot.gd and the screen tests.
func qa_mode(mode: String) -> void:
	shield_s = 0.0
	end_wait_s = 0.0
	_shield.visible = false
	_shield_left = 0.0
	close_sheet()
	match mode:
		"fresh":
			state.coach_done = false
			state.parked = {}
			state.start = []
			state.open_number(1)
			_quiet()
			show_play()
		"play", "choice", "stuck", "help", "way":
			state.coach_done = true
			state.start = []
			# Different trays and depths, so the captures do not repeat one position.
			var pick: Array = {"play": [93, 13], "way": [58, 4]}.get(mode, [64, 6])
			state.open_number(pick[0])
			for i in int(pick[1]):
				state.collect(state.way[i])
			_quiet()
			show_play()
			if mode == "choice" or mode == "help":
				var group := state.group_at(state.way[6])
				chosen = group
				_say_choice(group)
				_refresh()
			if mode == "way":
				show_way()
			if mode == "help":
				show_way()
				open_sheet("help")
			if mode == "stuck":
				stuck_answer = Solver.NO
				open_sheet("stuck")
		"warn":
			state.coach_done = true
			_open_a_stranding_choice()
		"end":
			state.coach_done = true
			state.start = []
			state.open_number(72)
			while not state.way.is_empty() and not state.board.is_empty():
				state.collect(state.way[state.history.size()])
			_quiet()
			show_play()
			open_sheet("end")
		"home":
			for n in [1, 2, 3, 4, 5, 6, 7, 11, 12, 13, 21]:
				state.cleared["n%d" % n] = true
			state.start = []
			state.open_number(14)
			show_home()
		"shore":
			for n in [1, 2, 3, 5]:
				state.cleared["n%d" % n] = true
				state.best["n%d" % n] = 300 + n * 11
			show_home()
			_open_shore(0)
		"settings", "language":
			state.coach_done = true
			show_play()
			open_sheet(mode)


## For captures: plays along a way until some group would strand a piece, and chooses it.
func _open_a_stranding_choice() -> void:
	for n in range(41, Levels.COUNT + 1):
		state.start = []
		state.open_number(n)
		for step in state.way.size():
			if step >= 3:
				for group in Rules.groups(state.board):
					if Rules.alone(state.board).is_empty() and not Rules.alone(Rules.take(state.board, group)).is_empty():
						show_play()
						chosen = group
						_say_choice(group)
						_refresh()
						return
			if step >= 9:
				break
			state.collect(state.way[step])
