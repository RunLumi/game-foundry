extends Control
## The pages that lie over the walk: help, menu, languages, gallery, one painting. One is open at a
## time; "Back" leads to where it was opened from. They are built when opened, so a change of
## language, text size or contrast only needs the open page again.

const Look = preload("res://scripts/look.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Progress = preload("res://scripts/progress.gd")
const SheetView = preload("res://scripts/sheet_view.gd")
const StepButton = preload("res://scripts/step_button.gd")
const IconButton = preload("res://scripts/icon_button.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const MOST_WIDE: float = 620.0
const PARENT: Dictionary = {"language": "menu", "painting": "gallery"}

signal closed

var game: Control
var current: String = ""
var column: VBoxContainer
var scroll: ScrollContainer
var close_button: Button
var painting: int = -1
## Replaced by tests; the real clipboard otherwise.
var clip_read: Callable = func() -> String: return DisplayServer.clipboard_get()
var clip_write: Callable = func(text: String) -> void: DisplayServer.clipboard_set(text)
var _told: String = ""


func _init(owner_: Control) -> void:
    game = owner_
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    resized.connect(_widths)


func is_open() -> bool:
    return current != ""


func open(name_: String) -> void:
    current = name_
    _told = ""
    _build()
    visible = true
    close_button.grab_focus(true)


func again() -> void:
    if is_open():
        var at: int = scroll.scroll_vertical
        var held: int = _controls().find(get_viewport().gui_get_focus_owner())
        _build()
        var now: Array = _controls()
        if held >= 0 and held < now.size():
            (now[held] as Control).grab_focus(true)
        await get_tree().process_frame
        if is_instance_valid(scroll):
            scroll.scroll_vertical = at


func _controls() -> Array:
    return column.find_children("*", "BaseButton", true, false)


func back() -> void:
    if PARENT.has(current):
        open(PARENT[current])
    else:
        close()


func close() -> void:
    if not is_open():
        return
    current = ""
    visible = false
    closed.emit()


func _build() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    var frame := VBoxContainer.new()
    frame.set_anchors_preset(Control.PRESET_FULL_RECT)
    frame.add_theme_constant_override("separation", 6)
    add_child(frame)
    var head := HBoxContainer.new()
    frame.add_child(head)
    var title := label(_title(), 28, Look.title)
    title.autowrap_mode = TextServer.AUTOWRAP_OFF
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.clip_text = true
    head.add_child(title)
    close_button = IconButton.new("close", I18n.t("Back"))
    close_button.pressed.connect(func() -> void:
        game.sound.page()
        back())
    head.add_child(close_button)
    scroll = ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.scroll_deadzone = 10
    frame.add_child(scroll)
    column = VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL | Control.SIZE_SHRINK_CENTER
    column.add_theme_constant_override("separation", 12)
    # Keeps the scroll bar off the words; it stands on the left where text runs from right to left.
    var side := MarginContainer.new()
    side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    side.add_theme_constant_override("margin_left" if I18n.direction() == Control.LAYOUT_DIRECTION_RTL else "margin_right", 12)
    scroll.add_child(side)
    side.add_child(column)
    Look.fit(title, 28, maxf(120.0, _area().x - 60.0))
    call("_" + current)
    _widths()
    _let_scroll(column)
    # The kit adds its privacy link a moment later.
    _let_scroll.call_deferred(column)


## A finger that starts on a button still pulls the page; the button then lets go.
func _let_scroll(part: Node) -> void:
    if not is_instance_valid(part):
        return
    for one in part.find_children("*", "BaseButton", true, false):
        (one as Control).mouse_filter = Control.MOUSE_FILTER_PASS


func _widths() -> void:
    if is_instance_valid(column):
        column.custom_minimum_size.x = minf(MOST_WIDE, _area().x - 20.0)


## The room of the page. While the page is closed it has no size of its own yet.
func _area() -> Vector2:
    return game.stage.size if size.x < 50.0 or not visible else size


func _title() -> String:
    match current:
        "help":
            return I18n.t("How to walk")
        "language":
            return I18n.t("Language")
        "gallery":
            return I18n.t("Gallery")
        "painting":
            return I18n.t(Painting.name_key(_shown_picture()))
    return I18n.t("Menu")


func label(text: String, base: int = 20, font: Font = null) -> Label:
    var out := Label.new()
    out.text = text
    out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    out.add_theme_font_size_override("font_size", Look.px(base))
    if font != null:
        out.add_theme_font_override("font", font)
    return out


## Smaller letters, never under 16, until the longest word fits.
func _shrink(one: Label, base: int, room: float) -> void:
    var size_: int = Look.px(base)
    for word in (one.text.split(" ") if I18n.spaced() else PackedStringArray()):
        while size_ > 16 and Look.text.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
            size_ -= 1
    one.add_theme_font_size_override("font_size", size_)


func button(text: String, action: Callable) -> Button:
    var out := Button.new()
    out.text = text
    out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    out.custom_minimum_size = Vector2(0.0, maxf(50.0, 50.0 * Look.scale))
    if action.is_valid():
        out.pressed.connect(action)
    return out


## Choices of equal width side by side; the chosen one is pressed in.
func choices(options: Array, chosen: Variant, action: Callable) -> Container:
    var made: Array = []
    for option in options:
        var one: Button = button(option[1], func() -> void: action.call(option[0]))
        one.toggle_mode = true
        one.add_theme_font_size_override("font_size", Look.px(18))
        one.set_pressed_no_signal(option[0] == chosen)
        made.append(one)
    return _row(made, 18)


## Buttons side by side, or one below the other when a word would not fit.
func _row(buttons: Array, base: int) -> Container:
    var room: float = (minf(MOST_WIDE, _area().x - 20.0) - 8.0 * (buttons.size() - 1)) / buttons.size() - 30.0
    var fits: bool = true
    for one in buttons:
        for word in (one as Button).text.split(" "):
            fits = fits and Look.bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(base)).x <= room
    var row: BoxContainer = HBoxContainer.new() if fits else VBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    for one in buttons:
        (one as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(one)
    return row


func toggle(text: String, key: String) -> void:
    var out := CheckButton.new()
    out.text = text
    out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    out.custom_minimum_size.y = 50.0
    out.set_pressed_no_signal(bool(game.data["settings"][key]))
    out.toggled.connect(func(on: bool) -> void: game.set_setting(key, on))
    column.add_child(out)


# --- Help ---------------------------------------------------------------------------------------

func _help() -> void:
    _picture_line("circle", I18n.t("Tap Step as each foot lands. When the circle closes, the time is right."))
    _picture_line("clear", I18n.t("Even steps leave clear ink."))
    _picture_line("pale", I18n.t("A long pause leaves pale ink. That is fine too."))
    _picture_line("blot", I18n.t("A hurried or uneven step makes the ink run."))
    _picture_line("undo", I18n.t("Step back lifts the last step off the paper."))
    _picture_line("gallery", I18n.t("Every finished walk hangs in the Gallery. There are 24 pictures to find."))
    _picture_line("pause", I18n.t("Calls and other apps only pause the walk."))
    column.add_child(HSeparator.new())
    column.add_child(label(I18n.t("Walking outside? Listen to the steps and look where you go. Put the phone away near traffic."), 18))


func _picture_line(kind: String, text: String) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    var picture := Control.new()
    picture.custom_minimum_size = Vector2(76.0, 64.0)
    picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
    picture.draw.connect(_draw_help.bind(picture, kind))
    row.add_child(picture)
    var words: Label = label(text)
    _shrink(words, 20, minf(MOST_WIDE, _area().x - 20.0) - 92.0)
    words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(words)
    column.add_child(row)


func _draw_help(on: Control, kind: String) -> void:
    var c: Vector2 = on.size * 0.5
    match kind:
        "circle":
            on.draw_circle(c, 20.0, Look.moss(), true, -1.0, true)
            StepButton.draw_ring(on, c, 26.0, 1.0, Look.ink(), 5.0)
        "clear", "pale":
            var ink := Color(Look.ink(), 1.0 if kind == "clear" else 0.3)
            on.draw_colored_polygon(PackedVector2Array([c + Vector2(-34, 22), c + Vector2(-8, -18), c + Vector2(6, 0), c + Vector2(16, -9), c + Vector2(34, 22)]), Color(ink, ink.a * 0.35))
            if kind == "clear":
                on.draw_polyline(PackedVector2Array([c + Vector2(-34, 22), c + Vector2(-8, -18), c + Vector2(6, 0), c + Vector2(16, -9), c + Vector2(34, 22)]), ink, 4.0, true)
        "blot":
            SheetView.draw_blot(on, c, 17.0, 4)
        "pause":
            for x in [-9.0, 9.0]:
                on.draw_line(c + Vector2(x, -14), c + Vector2(x, 14), Look.ink(), 6.0, true)
        _:
            IconButton.draw_sign(on, kind, c, 18.0, Look.ink())


# --- Menu ---------------------------------------------------------------------------------------

func _menu() -> void:
    var settings: Dictionary = game.data["settings"]
    column.add_child(label(I18n.t("Pace of new walks")))
    column.add_child(choices(Rules.PACES.map(func(key: String) -> Array: return [key, Words.pace(key)]), settings["pace"],
        func(key: String) -> void: game.set_setting("pace", key)))
    toggle(I18n.t("Circle that shows the beat"), "circle")
    toggle(I18n.t("Sound"), "sound")
    toggle(I18n.t("Vibration"), "vibration")
    column.add_child(label(I18n.t("Text size")))
    column.add_child(choices([[1.0, "100%"], [1.25, "125%"], [1.5, "150%"]], settings["text_scale"],
        func(scale_: float) -> void: game.set_setting("text_scale", scale_)))
    toggle(I18n.t("High contrast"), "high_contrast")
    toggle(I18n.t("Reduce motion"), "reduce_motion")
    # The kit's switch and its link to the privacy policy carry English keys and translate themselves.
    var shared := VBoxContainer.new()
    shared.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
    shared.add_theme_constant_override("separation", 12)
    column.add_child(shared)
    Telemetry.switch_in(shared)
    var lang: String = settings["lang"]
    column.add_child(button("%s: %s" % [I18n.t("Language"), I18n.name_of(lang) if lang != "" else I18n.t("Same as the device")],
        func() -> void: open("language")))
    if Rules.is_started(game.state) and not Rules.is_done(game.state):
        _asking("restart", I18n.t("Start this walk again"), I18n.t("Start this walk again? The ink so far is lost."),
            I18n.t("Start again"), func() -> void:
                game.restart_walk()
                close())
    column.add_child(HSeparator.new())
    column.add_child(label(I18n.t("Backup of all walks and settings"), 18))
    column.add_child(button(I18n.t("Copy backup"), func() -> void:
        clip_write.call(Progress.to_backup(game.data))
        _tell(I18n.t("Copied. Paste it into a note to keep it."))))
    _asking("restore", I18n.t("Paste backup"), I18n.t("Replace the walks on this device with the copied backup?"), I18n.t("Replace"), func() -> void:
        var found: Dictionary = Progress.from_backup(clip_read.call())
        if found.is_empty():
            _tell(I18n.t("No Slowstep backup was copied."))
        else:
            game.take_over(found)
            _tell(I18n.t("The backup is back.")))


## A button that asks before it acts.
func _asking(id: String, text: String, question: String, yes: String, action: Callable) -> void:
    var box := VBoxContainer.new()
    box.name = id
    box.add_theme_constant_override("separation", 8)
    column.add_child(box)
    var first: Button = button(text, Callable())
    box.add_child(first)
    var ask := VBoxContainer.new()
    ask.add_theme_constant_override("separation", 8)
    ask.visible = false
    box.add_child(ask)
    ask.add_child(label(question))
    var no: Button = button(I18n.t("Keep it"), func() -> void:
        ask.visible = false
        first.visible = true
        first.grab_focus(true))
    var go: Button = button(yes, action)
    ask.add_child(_row([no, go], 20))
    first.pressed.connect(func() -> void:
        first.visible = false
        ask.visible = true
        no.grab_focus(true)
        await get_tree().process_frame
        if is_instance_valid(ask) and is_instance_valid(scroll):
            scroll.ensure_control_visible(ask))


## One line at the end of the menu that says what has just happened.
func _tell(text: String) -> void:
    _told = text
    await again()
    if current != "menu":
        return
    var line: Label = label(_told)
    line.name = "Told"
    column.add_child(line)
    await get_tree().process_frame
    if is_instance_valid(line) and is_instance_valid(scroll):
        scroll.ensure_control_visible(line)


func _language() -> void:
    var chosen: String = game.data["settings"]["lang"]
    var options: Array = [["", I18n.t("Same as the device")]]
    options.append_array(I18n.offered())
    for option in options:
        var one: Button = button(option[1], func() -> void: game.set_setting("lang", option[0]))
        one.toggle_mode = true
        one.set_pressed_no_signal(option[0] == chosen)
        column.add_child(one)


# --- Gallery ------------------------------------------------------------------------------------

func _gallery() -> void:
    var walks: Array = game.data["walks"]
    column.add_child(label(I18n.t("Pictures found: %d of %d") % [(game.data["found"] as Array).size(), Painting.COUNT]))
    if walks.is_empty():
        column.add_child(label(I18n.t("Your first finished walk will hang here.")))
        return
    var grid := GridContainer.new()
    grid.columns = 3 if _area().x >= 560.0 else 2
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 16)
    column.add_child(grid)
    column.add_child(label(I18n.t("The last %d walks are kept.") % Gallery.LIMIT, 18))
    # The first screen at once, the rest two a frame, so that the page opens without a wait.
    for i in range(walks.size()):
        if i >= 6 and i % 2 == 0:
            await get_tree().process_frame
            if not is_instance_valid(grid):
                return
        var hung: Button = _hung(walks[walks.size() - 1 - i])
        hung.mouse_filter = Control.MOUSE_FILTER_PASS
        grid.add_child(hung)


func _hung(record: Dictionary) -> Button:
    var n: int = int(record["n"])
    var walked: Dictionary = Gallery.replay(record)
    var name_: String = I18n.t(Painting.name_key(Painting.index_for(int(record["seed"]))))
    var out := Button.new()
    out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    out.accessibility_name = "%s. %s. %s" % [name_, I18n.t("Walk %d") % n, Words.marks(walked)]
    for state_ in ["normal", "hover", "pressed"]:
        out.add_theme_stylebox_override(state_, StyleBoxEmpty.new())
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_FULL_RECT)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_theme_constant_override("separation", 4)
    out.add_child(box)
    var view := SheetView.new()
    view.small = true
    view.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(view)
    view.show_walk(walked, n)
    var words: Label = label(name_, 18)
    words.mouse_filter = Control.MOUSE_FILTER_IGNORE
    words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    words.max_lines_visible = 2
    _shrink(words, 18, (minf(MOST_WIDE, _area().x - 20.0) - 28.0) / (3 if _area().x >= 560.0 else 2))
    box.add_child(words)
    out.custom_minimum_size.y = 186.0 + 62.0 * Look.scale
    out.pressed.connect(func() -> void:
        game.sound.page()
        painting = n
        open("painting"))
    return out


func _shown_picture() -> int:
    return Painting.index_for(int(Gallery.find(game.data, painting).get("seed", 0)))


func _painting() -> void:
    var record: Dictionary = Gallery.find(game.data, painting)
    if record.is_empty():
        return
    var walked: Dictionary = Gallery.replay(record)
    var view := SheetView.new()
    var wide: float = minf(MOST_WIDE, _area().x - 20.0)
    view.custom_minimum_size.y = clampf(minf(wide * 1.28, _area().y * 0.74), 200.0, 760.0)
    view.accessibility_name = I18n.t(Painting.name_key(_shown_picture()))
    column.add_child(view)
    view.show_walk(walked, painting)
    column.add_child(label("%s · %s" % [I18n.t("Walk %d") % painting, I18n.t("%d steps") % int(walked["target"])]))
    column.add_child(label(Words.marks(walked)))
    _asking("delete", I18n.t("Take this painting down"), I18n.t("Take it down for good? This cannot be undone."), I18n.t("Take down"), func() -> void:
        game.remove_walk(painting)
        open("gallery"))
