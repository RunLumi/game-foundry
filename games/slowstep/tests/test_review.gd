extends SceneTree
## One check for each finding of the independent review of 1.1.0 (run 20270102-0403).

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Shot = preload("res://tools/shot.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    _run.call_deferred()


func _wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.DAMAGED_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(n: int) -> void:
    for i in range(n):
        await process_frame


func _mouse(at: Vector2, down: bool) -> void:
    var e := InputEventMouseButton.new()
    e.button_index = MOUSE_BUTTON_LEFT
    e.position = at
    e.global_position = at
    e.pressed = down
    Input.parse_input_event(e)


func _drag(from: Vector2, by: Vector2) -> void:
    _mouse(from, true)
    await _frames(2)
    for i in range(1, 11):
        var e := InputEventMouseMotion.new()
        e.position = from + by * i / 10.0
        e.global_position = e.position
        e.relative = by / 10.0
        e.button_mask = MOUSE_BUTTON_MASK_LEFT
        Input.parse_input_event(e)
        await _frames(2)
    _mouse(from + by, false)
    await _frames(3)


func _space(down: bool) -> void:
    var e := InputEventKey.new()
    e.keycode = KEY_SPACE
    e.physical_keycode = KEY_SPACE
    e.pressed = down
    root.push_input(e, true)


func _run() -> void:
    _wipe()
    _late_is_pale()
    root.size = Vector2i(414, 896)
    Input.emulate_touch_from_mouse = true   # or the scroll area takes this machine for one without touch
    var full: Dictionary = Progress.fresh()
    for n in range(1, 61):
        full["walks"].append(Shot.record(n, 80, 80, true))
    full["walk_number"] = 61
    full["settings"]["intro_seen"] = true
    Progress.save(full)
    var began: int = Time.get_ticks_msec()
    Progress.load_result()
    var load_ms: int = Time.get_ticks_msec() - began
    print("the fullest save loads in %d ms" % load_ms)
    expect(load_ms < 400, "the fullest save loads quickly (%d ms)" % load_ms)
    var app: Control = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _frames(4)
    await _pages_follow_the_finger(app)
    await _space_is_one_step(app)
    await _focus_stays(app)
    _chips_speak_the_language(app)
    _says_when_not_saved(app)
    _damaged_save_is_kept()
    _wipe()
    app.queue_free()
    print("Slowstep review: %d checks, %d failures" % [checks, failures])
    await create_timer(0.5).timeout   # the audio server lets go of the last note, or it counts as leaked
    quit(1 if failures > 0 else 0)


func _late_is_pale() -> void:
    for pace in Rules.PACES:
        var even: float = float(Rules.BANDS[pace]["low"]) + 0.2
        for late in [float(Rules.BANDS[pace]["high"]) + 0.01, even + float(Rules.BANDS[pace]["even"]) + 0.01, 6.0, 90.0]:
            var state: Dictionary = Rules.new_walk(5, pace, 20)
            for t in [1.0, 1.0 + even, 1.0 + even * 2.0]:
                state = Rules.add_step(state, t)["state"]
            var got: Dictionary = Rules.add_step(state, 1.0 + even * 2.0 + late)
            expect(got["outcome"] == "loose" and got["why"] == "late", "%s: a step after %.2f s is pale, not %s" % [pace, late, got["outcome"]])


func _pages_follow_the_finger(app: Control) -> void:
    for page in ["language", "menu", "gallery"]:
        # How tall a line is depends on the fonts of the machine: at 100% the menu fits this screen on Linux.
        app.set_setting("text_scale", 1.5 if page == "menu" else 1.0)
        app._open(page)
        await _frames(40)
        var beyond: float = app.pages.scroll.get_v_scroll_bar().max_value - app.pages.scroll.size.y
        expect(beyond > 60.0, "%s is longer than the screen (%d)" % [page, beyond])
        var lang: String = app.data["settings"]["lang"]
        var target: Button = null
        for b in app.pages.column.find_children("*", "Button", true, false):
            var r: Rect2 = (b as Button).get_global_rect()
            if r.get_center().y > 480.0 and r.get_center().y < 800.0:
                target = b
        expect(target != null, page + " has a button in the lower half")
        if target != null:
            await _drag(target.get_global_rect().get_center(), Vector2(0.0, -260.0))
            expect(app.pages.scroll.scroll_vertical > 60, "%s follows a finger that starts on a button (%d)" % [page, app.pages.scroll.scroll_vertical])
        expect(app.pages.current == page and app.data["settings"]["lang"] == lang, page + ": the drag presses nothing")
        app.pages.close()
        await _frames(2)
    app.set_setting("text_scale", 1.0)


func _space_is_one_step(app: Control) -> void:
    for holder in [app.step_button, app.menu_button, null]:
        if holder == null:
            root.gui_release_focus()
        else:
            holder.grab_focus()
        app._clock_base_ms += 2000
        var before: int = Rules.steps(app.state)
        _space(true)
        _space(false)
        await _frames(2)
        expect(Rules.steps(app.state) == before + 1, "one press of the space bar is one step, not %d" % (Rules.steps(app.state) - before))
        expect(not app.pages.is_open(), "and opens no page")


func _focus_stays(app: Control) -> void:
    app._open("menu")
    await _frames(3)
    var switches: Array = app.pages.column.find_children("*", "CheckButton", true, false)
    (switches[1] as Control).grab_focus()
    var name_: String = switches[1].text
    (switches[1] as CheckButton).button_pressed = not (switches[1] as CheckButton).button_pressed
    await _frames(3)
    var now: Control = root.gui_get_focus_owner()
    expect(now is CheckButton and now.text == name_, "the focus stays on the switch that was pressed")
    app.pages.close()


func _chips_speak_the_language(app: Control) -> void:
    app.restart_walk()
    app.set_setting("text_scale", 1.5)
    app.set_setting("lang", "zu")
    app.set_setting("lang", "en")
    app.set_setting("text_scale", 1.0)
    for chip in app.chips.get_children():
        expect(chip.accessibility_name == "", "a length has no spoken name left from another language")


func _says_when_not_saved(app: Control) -> void:
    app._on_step_pressed()
    app._unsaved = true
    app._refresh()
    expect(app.status.visible and app.status.text == "Not saved: the storage is full.", "a failed save is said")
    app._unsaved = false


func _damaged_save_is_kept() -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string("{ not a save")
    file.close()
    expect(Progress.load_result()["recovered"], "a damaged save is noticed")
    expect(FileAccess.get_file_as_string(Progress.DAMAGED_PATH) == "{ not a save", "and kept aside")
