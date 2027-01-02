extends Control
## Slowstep: one page with the sheet of paper, the Step button and very few words. Turns taps (or the
## space bar) into times for the pure rules. Everything else lies on pages.gd. Nothing is measured:
## no sensors, no permissions.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/look.gd")
const Pages = preload("res://scripts/pages.gd")
const Sound = preload("res://scripts/sound.gd")
const SheetView = preload("res://scripts/sheet_view.gd")
const StepButton = preload("res://scripts/step_button.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE: int = 10
const MARGIN: int = 16
const GAP: float = 10.0
## After the last step the button rests, so that a foot still in the beat does not open a new walk.
const REST_SECONDS: float = 1.6
const REVIEW_SECONDS: float = 3.0
const TEACHING_STEPS: int = 6

var data: Dictionary = {}
var state: Dictionary = {}
var stage: Control
var head: HBoxContainer
var title: Label
var undo_button: Button
var gallery_button: Button
var help_button: Button
var menu_button: Button
var sheet: SheetView
var plate_name: Label
var plate_count: Label
var step_button: StepButton
var chips: HBoxContainer
var status: Label
var pages: Pages
var sound: Sound
var why: String = ""
var _ground: ColorRect
var _clock_base_ms: int = 0
var _recovered: bool = false
var _unsaved: bool = false
var _finished_at: float = -INF
var _review := ReviewBridge.new()
var _opener: Control = null
var _plate := Rect2()


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
    var loaded: Dictionary = Progress.load_result()
    data = loaded["data"]
    _recovered = bool(loaded["recovered"])
    _review.load_state()
    _ground = ColorRect.new()
    _ground.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(_ground)
    sound = Sound.new()
    add_child(sound)
    var frame := MarginContainer.new()
    frame.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        frame.add_theme_constant_override("margin_" + side, MARGIN if side in ["left", "right"] else 10)
    add_child(frame)
    SafeArea.attach(frame)
    stage = Control.new()
    frame.add_child(stage)
    pages = Pages.new(self)
    frame.add_child(pages)
    pages.closed.connect(_on_page_closed)
    _build()
    _take_walk()
    stage.resized.connect(_layout)
    get_window().focus_exited.connect(pause_walk)
    dress()


## Takes over the walk of the save. One that had begun goes on with a new beat.
func _take_walk() -> void:
    state = Progress.current_state(data)
    if state.is_empty() or not Rules.is_started(state):
        _lay_new_sheet()
        return
    _clock_base_ms = maxi(_clock_base_ms, _ms(float(state["last_event_t"])) + 1000 - int(Time.get_ticks_msec()))
    if not Rules.is_done(state):
        var carried: Dictionary = Rules.renewed(state, _now())
        if carried != state:
            state = carried
            _save()
    pause_walk()


func _build() -> void:
    head = HBoxContainer.new()
    head.add_theme_constant_override("separation", 2)
    stage.add_child(head)
    title = _label()
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.clip_text = true
    head.add_child(title)
    undo_button = _icon("undo", undo_step)
    gallery_button = _icon("gallery", _open.bind("gallery"))
    help_button = _icon("help", _open.bind("help"))
    menu_button = _icon("menu", _open.bind("menu"))
    sheet = SheetView.new()
    sheet.add_to_group("board")
    stage.add_child(sheet)
    plate_name = _label()
    plate_name.clip_text = true
    plate_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    stage.add_child(plate_name)
    plate_count = _label()
    plate_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    plate_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    stage.add_child(plate_count)
    step_button = StepButton.new()
    step_button.add_to_group("primary")
    # The step counts when the finger comes down, like a foot, not when it is lifted.
    step_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
    step_button.pressed.connect(_on_step_pressed)
    stage.add_child(step_button)
    chips = HBoxContainer.new()
    chips.add_theme_constant_override("separation", 8)
    stage.add_child(chips)
    for key in Rules.LENGTH_ORDER:
        var chip := Button.new()
        chip.toggle_mode = true
        chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        chip.clip_text = true
        chip.pressed.connect(choose_length.bind(key))
        chips.add_child(chip)
    status = _label()
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    status.accessibility_live = AccessibilityServer.LIVE_POLITE
    stage.add_child(status)


func _label() -> Label:
    var out := Label.new()
    out.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return out


func _icon(kind: String, action: Callable) -> Button:
    var out := IconButton.new(kind)
    out.pressed.connect(action)
    head.add_child(out)
    return out


## Puts on language, text size, contrast and sound as chosen, then lays everything out again.
func dress() -> void:
    var settings: Dictionary = data["settings"]
    Look.scale = float(settings["text_scale"])
    Look.high_contrast = bool(settings["high_contrast"])
    I18n.apply(settings["lang"])
    if not Look.load_fonts(pages.current in ["menu", "language"]):
        TranslationServer.set_locale("en")
    layout_direction = I18n.direction()
    sound.sound = bool(settings["sound"])
    sound.vibration = bool(settings["vibration"])
    sheet.motion = not bool(settings["reduce_motion"])
    step_button.motion = sheet.motion
    step_button.guide = bool(settings["circle"])
    _ground.color = Look.table()
    theme = Look.theme()
    title.text = "Slowstep"
    title.add_theme_font_override("font", Look.title)
    plate_name.add_theme_font_override("font", Look.title)
    plate_count.add_theme_font_override("font", Look.bold)
    status.add_theme_font_size_override("font_size", Look.px(18))
    for pair in [[undo_button, I18n.t("Step back")], [gallery_button, I18n.t("Gallery")], [help_button, I18n.t("Help")], [menu_button, I18n.t("Menu")]]:
        pair[0].accessibility_name = pair[1]
        pair[0].tooltip_text = pair[1]
        pair[0].queue_redraw()
    sheet.show_walk(state, int(data["walk_number"]))
    _layout()
    pages.again()


## Places by hand: whatever the words do, Step never moves during a walk.
func _layout() -> void:
    if state.is_empty() or stage.size.x < 50.0:
        return
    var area: Vector2 = stage.size
    var wide: bool = area.x > area.y
    var head_h: float = maxf(48.0, ceilf(35.0 * Look.scale))
    var plate_h: float = ceilf(34.0 * Look.scale)
    var foot_h: float = ceilf(maxf(52.0, 58.0 * Look.scale))
    var left: float = 0.0
    var across: float = area.x
    var top: float = 0.0
    var step_h: float
    if wide:
        var sheet_w: float = minf(minf(area.x * 0.56, area.y * 1.25), area.x - 18.0 - 290.0)
        sheet.position = Vector2(0.0, 0.0)
        sheet.size = Vector2(sheet_w, area.y)
        left = sheet_w + 18.0
        across = area.x - left
        step_h = clampf(area.y - head_h - plate_h - foot_h - 3.0 * GAP, 84.0, 260.0)
        top = maxf(0.0, (area.y - head_h - plate_h - foot_h - step_h - 3.0 * GAP) * 0.5)
        _put(head, left, 0.0, across, head_h)
        top += head_h + GAP
    else:
        step_h = clampf(area.y * 0.19, 100.0, 210.0)
        _put(head, 0.0, 0.0, across, head_h)
        var rest: float = area.y - head_h - plate_h - step_h - foot_h - 4.0 * GAP
        var sheet_h: float = minf(rest, across * 1.28)
        top = head_h + GAP + (rest - sheet_h) * 0.4
        sheet.position = Vector2(0.0, top)
        sheet.size = Vector2(across, sheet_h)
        top += sheet_h + GAP
    _plate = Rect2(left, top, across, plate_h)
    _put(step_button, left, top + plate_h + GAP, across, step_h)
    _put(chips, left, top + plate_h + step_h + 2.0 * GAP, across, 50.0)
    _put(status, left, top + plate_h + step_h + 2.0 * GAP, across, foot_h)
    _refresh()


## The line under the sheet: before the first step one text, then name and count.
func _lay_plate(begun: bool) -> void:
    var count_w: float = _count_width() if begun else 0.0
    plate_count.visible = begun
    _put(plate_name, _plate.position.x, _plate.position.y, _plate.size.x - count_w - (8.0 if begun else 0.0), _plate.size.y)
    _put(plate_count, _plate.end.x - count_w, _plate.position.y, count_w, _plate.size.y)


## Room for the widest count of this walk, so that the name gets the rest and nothing moves on the way.
func _count_width() -> float:
    var target: int = int(state["target"])
    var widest: String = I18n.clue("%d / %d" % [target, target])
    return minf(96.0 * Look.scale, ceilf(Look.bold.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(20)).x) + 4.0)


func _put(node: Control, x: float, y: float, w: float, h: float) -> void:
    node.position = Vector2(stage.size.x - x - w if layout_direction == Control.LAYOUT_DIRECTION_RTL and node != head else x, y)
    node.size = Vector2(w, h)


func _refresh() -> void:
    var done: bool = Rules.is_done(state)
    var begun: bool = Rules.steps(state) > 0
    var n: int = int(data["walk_number"])
    _lay_plate(begun)
    title.visible = head.size.x > 200.0 + 110.0 * minf(1.0, Look.scale)
    Look.fit(title, 28, maxf(60.0, head.size.x - 4.0 * 50.0 - 6.0))
    var picture: String = I18n.t(Painting.name_key(Painting.index_for(int(state["seed"]))))
    plate_name.text = picture if begun else I18n.t("Walk %d") % n
    Look.fit(plate_name, 22, plate_name.size.x)
    plate_count.text = I18n.clue("%d / %d" % [Rules.steps(state), int(state["target"])])
    Look.fit(plate_count, 20, plate_count.size.x)
    undo_button.disabled = not Rules.can_undo(state)
    undo_button.queue_redraw()
    chips.visible = not begun
    status.visible = begun
    for i in range(Rules.LENGTH_ORDER.size()):
        var chip: Button = chips.get_child(i)
        chip.accessibility_name = ""
        chip.text = I18n.t("%d steps") % Rules.target_for(Rules.LENGTH_ORDER[i])
        chip.set_pressed_no_signal(Rules.LENGTH_ORDER[i] == str(data["length"]))
        _fit_chip(chip, Rules.target_for(Rules.LENGTH_ORDER[i]))
    step_button.disabled = done and _now() - _finished_at < REST_SECONDS
    step_button.set_caption(I18n.t("Next walk") if done else I18n.t("Step"))
    if not begun and (_recovered or not bool(data["settings"]["intro_seen"])):
        plate_name.text = I18n.t("A fresh page: the save was damaged.") if _recovered else I18n.t("Tap Step as each foot lands")
        Look.fit(plate_name, 22, plate_name.size.x)
    status.text = _status(done)
    _fit_status()
    sheet.accessibility_name = "%s, %d / %d. %s" % [picture if begun else I18n.t("Walk %d") % n, Rules.steps(state), int(state["target"]), Words.marks(state)]
    _measure()


func _fit_chip(chip: Button, steps: int) -> void:
    var room: float = (chips.size.x - 16.0) / 3.0 - 32.0
    var size_: int = Look.px(18)
    while size_ > 16 and Look.bold.get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
        size_ -= 1
    if Look.bold.get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
        chip.accessibility_name = chip.text
        chip.text = str(steps)   # the word for steps is too long for this language
    chip.add_theme_font_size_override("font_size", size_)


## The status stands in its two lines: smaller letters, never under 16, where a language needs more.
func _fit_status() -> void:
    var size_: int = Look.px(18)
    while size_ > 16 and Look.text.get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_CENTER, status.size.x, size_).y > status.size.y:
        size_ -= 1
    status.add_theme_font_size_override("font_size", size_)


func _status(done: bool) -> String:
    if _unsaved:
        return I18n.t("Not saved: the storage is full.")
    if done:
        return Words.marks(state)
    if why != "":
        return Words.why(why)
    var prompt: int = Rules.current_prompt(state)
    if prompt >= 0:
        return Words.prompts()[prompt]
    if Rules.steps(state) < TEACHING_STEPS and bool(data["settings"]["circle"]):
        return I18n.t("Step when the circle closes.")
    return ""


func _process(_delta: float) -> void:
    if state.is_empty() or pages.is_open():
        return
    _measure()
    if Rules.is_done(state):
        var since: float = _now() - _finished_at
        if step_button.disabled and since >= REST_SECONDS:
            _refresh()
        if since > REVIEW_SECONDS and since < REVIEW_SECONDS + 1.0:
            _finished_at = -INF
            _review.maybe_request_review(RELEASE, true)
    elif Rules.current_prompt(state) >= 0:
        state = Rules.tick(state, _now())
        if Rules.current_prompt(state) < 0:
            _refresh()


func _measure() -> void:
    var last: float = float(state["last_step_t"])
    step_button.measure(Rules.window(state), 0.0 if last < 0.0 or Rules.is_done(state) else _now() - last)


## On the page of the walk the space bar always means one step, whichever button has the focus; Enter
## presses the focused button.
func _input(event: InputEvent) -> void:
    var key := event as InputEventKey
    if key == null or key.keycode != KEY_SPACE or pages.is_open():
        return
    get_viewport().set_input_as_handled()
    if key.pressed and not key.echo and not step_button.disabled:
        _on_step_pressed()


func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
            pause_walk()
        NOTIFICATION_WM_GO_BACK_REQUEST:
            if pages != null and pages.is_open():
                pages.back()
            else:
                get_tree().quit()


## Times are whole milliseconds, so they come back from the save file exactly.
func _now() -> float:
    return float(Time.get_ticks_msec() + _clock_base_ms) / 1000.0


static func _ms(t: float) -> int:
    return roundi(t * 1000.0)


func _save() -> void:
    data["current"] = Gallery.record_of(state, int(data["walk_number"]))
    _unsaved = not Progress.save(data)


func _on_step_pressed() -> void:
    if Rules.is_done(state):
        if _now() - _finished_at >= REST_SECONDS:
            next_walk()
        return
    var result: Dictionary = Rules.add_step(state, _now())
    if not result["ok"]:
        return
    state = result["state"]
    why = result["why"]
    _recovered = false
    data["settings"]["intro_seen"] = true
    sound.step(int(state["seed"]), Rules.steps(state) - 1, result["outcome"])
    if Rules.is_done(state):
        data = Gallery.finish(data, state)
        _finished_at = _now()
        sound.finish()
        _review.record_completion(_review.completions() + 1)
    _save()
    sheet.show_walk(state, int(data["walk_number"]), true)
    _refresh()


func undo_step() -> void:
    if not Rules.can_undo(state):
        return
    state = Rules.undo(state, _now())
    why = ""
    sound.page()
    _save()
    sheet.show_walk(state, int(data["walk_number"]))
    _refresh()


## A call, another app, an opened page: the beat starts again, nothing is marked.
func pause_walk() -> void:
    if state.is_empty() or Rules.steps(state) == 0 or Rules.is_done(state) or state["events"].back()["k"] != "s":
        return
    state = Rules.paused(state, _now())
    _save()
    if step_button != null:
        _measure()


func choose_length(key: String) -> void:
    if Rules.steps(state) == 0:
        data["length"] = key
        _lay_new_sheet()
        _save()
        sheet.show_walk(state, int(data["walk_number"]))
    _refresh()


func next_walk() -> void:
    if not Rules.is_done(state):
        return
    data["walk_number"] = int(data["walk_number"]) + 1
    sound.page()
    restart_walk()


func restart_walk() -> void:
    _lay_new_sheet()
    _save()
    sheet.show_walk(state, int(data["walk_number"]))
    _refresh()


func _lay_new_sheet() -> void:
    why = ""
    state = Rules.new_walk(Rules.seed_for_walk(int(data["walk_number"])), str(data["settings"]["pace"]), Rules.target_for(str(data["length"])))


func set_setting(key: String, value: Variant) -> void:
    data["settings"][key] = value
    if key == "pace" and Rules.steps(state) == 0:
        _lay_new_sheet()
    _save()
    dress()


func remove_walk(n: int) -> void:
    data = Gallery.remove(data, n)
    _save()


## A backup replaces everything on this device.
func take_over(found: Dictionary) -> void:
    data = found
    why = ""
    _take_walk()
    _save()
    dress()


func _open(name_: String) -> void:
    pause_walk()
    sound.page()
    _opener = get_viewport().gui_get_focus_owner()
    stage.visible = false
    if name_ == "menu":
        Look.load_fonts(true)
    pages.open(name_)


func _on_page_closed() -> void:
    stage.visible = true
    _layout()
    if _opener != null and is_instance_valid(_opener):
        _opener.grab_focus(true)
