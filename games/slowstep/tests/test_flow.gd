extends "res://tests/base.gd"
## A player's way through the real scene, by its buttons.

const SIZE: Vector2i = Vector2i(414, 896)


func run() -> void:
    await _first_walk()
    await _space_on_focused_step()
    await _leaving()
    await _undo_length_pace()
    await _pages_and_back()
    await _asking()
    await _settings_and_backup()
    await _sound()
    finish("flow")


func _first_walk() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    expect(not app.pages.is_open() and app.step_button.is_visible_in_tree() and not app.step_button.disabled, "a first start can step at once")
    expect(app.sound.last_played == "", "nothing sounds before a touch")
    var completions: int = app._review.completions()
    touch(app.step_button)
    await frames()
    expect(Rules.steps(app.state) == 1, "one real touch is one step")
    expect(app.plate_count.text == "1 / 20", "the count says 1 / 20: " + app.plate_count.text)
    advance(app, 1.8)
    var space := InputEventKey.new()
    space.keycode = KEY_SPACE
    space.physical_keycode = KEY_SPACE
    space.pressed = true
    app.get_viewport().gui_release_focus()
    app.get_viewport().push_input(space, true)
    await frames()
    expect(Rules.steps(app.state) == 2, "the space bar steps (%d)" % Rules.steps(app.state))
    advance(app, 1.8)
    while Rules.steps(app.state) < 19:
        step(app)
    press(app.step_button)
    expect(Rules.is_done(app.state) and app.plate_count.text == "20 / 20", "the walk ends at 20")
    expect(Rules.count(app.state, "clean") == 20, "every even step is clear (%d)" % Rules.count(app.state, "clean"))
    expect(app.data["walks"].size() == 1 and Progress.load_saved()["walks"].size() == 1, "the finished walk hangs")
    expect(app.data["found"].size() == 1, "its picture is found")
    expect(app._review.completions() == completions + 1, "review counts one completion")
    expect(app.step_button.disabled, "the button rests after the last step")
    advance(app, 0.5)
    app.step_button.pressed.emit()
    app.get_viewport().push_input(space, true)
    await frames()
    expect(app.data["walk_number"] == 1 and Rules.is_done(app.state), "a tap inside the rest opens nothing")
    expect(app._review.completions() == completions + 1, "and counts nothing")
    advance(app, 1.5)
    await frames(3)
    expect(not app.step_button.disabled, "the button wakes")
    press(app.step_button)
    expect(app.data["walk_number"] == 2 and Rules.steps(app.state) == 0, "then a tap lays a new sheet")
    expect(app.chips.visible, "with the lengths")
    advance(app, 1.0)
    walk_to_end(app)
    expect(app._review.completions() == completions + 2 and app.data["walks"].size() == 2, "the second walk counts once too")
    await free_app(app)
    app = await make_app(SIZE)
    expect(Rules.is_done(app.state) and app.data["walk_number"] == 2 and app.data["walks"].size() == 2, "a finished walk is still there after a restart")
    expect(not app.step_button.disabled, "and the next one can start")
    press(app.step_button)
    expect(app.data["walk_number"] == 3, "walk 3")
    await free_app(app)


## After a touch or a Tab the Step button has the focus: one space is still one step.
func _space_on_focused_step() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    step(app)
    app.step_button.grab_focus()
    for down in [true, false]:
        var space := InputEventKey.new()
        space.keycode = KEY_SPACE
        space.physical_keycode = KEY_SPACE
        space.pressed = down
        app.get_viewport().push_input(space, true)
        await create_timer(0.1).timeout
    expect(Rules.steps(app.state) == 2, "one space on the focused Step button is one step, not %d: %s" % [Rules.steps(app.state) - 1, str(app.state["outcomes"])])
    await free_app(app)


func _leaving() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    var ways: Dictionary = {
        "focus out": func() -> void: app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT),
        "paused": func() -> void: app.notification(Node.NOTIFICATION_APPLICATION_PAUSED),
        "window focus": func() -> void: app.get_window().focus_exited.emit(),
        "menu": func() -> void:
            press(app.menu_button)
            app.pages.close(),
        "help": func() -> void:
            press(app.help_button)
            app.pages.close(),
        "gallery": func() -> void:
            press(app.gallery_button)
            app.pages.close(),
    }
    step(app)
    step(app)
    for way in ways:
        for gap in [0.2, 90.0]:
            ways[way].call()
            expect(app.state["events"].back()["k"] == "p", way + " pauses the walk")
            expect(Progress.load_saved()["current"]["events"].back()["k"] == "p", way + ": saved")
            var before: int = Rules.steps(app.state)
            advance(app, gap)
            step(app)
            expect(Rules.steps(app.state) == before + 1 and app.state["outcomes"].back() == "clean", "%s, %.1f s: no mark" % [way, gap])
    expect((app.state["extra_blots"] as Array).is_empty() and Rules.count(app.state, "clean") == Rules.steps(app.state), "no blot at all")
    var events: int = app.state["events"].size()
    app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    advance(app, 1.0)
    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(app.state["events"].size() == events + 1, "two notices are one pause")
    var walked: int = Rules.steps(app.state)
    await free_app(app)
    app = await make_app(SIZE)
    expect(Rules.steps(app.state) == walked, "the walk goes on after a restart")
    step(app)
    expect(app.state["outcomes"].back() == "clean", "with a new beat")
    await free_app(app)


func _undo_length_pace() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    expect(app.undo_button.disabled and app.chips.visible, "blank sheet: no undo, lengths offered")
    press(app.chips.get_child(1))
    expect(app.state["target"] == 40 and app.data["length"] == "medium", "medium chosen")
    press(app.chips.get_child(2))
    expect(app.state["target"] == 80 and app.plate_count.text == "0 / 80", "long chosen")
    press(app.chips.get_child(0))
    app.set_setting("pace", "walking")
    expect(app.state["pace"] == "walking", "a blank sheet takes the new pace")
    app.set_setting("pace", "normal")
    step(app)
    expect(not app.chips.visible and not app.undo_button.disabled, "after a step: no lengths, undo offered")
    app.choose_length("long")
    expect(app.state["target"] == 20 and app.data["length"] == "short", "the length cannot change mid walk")
    app.set_setting("pace", "slow")
    expect(app.state["pace"] == "normal" and app.data["settings"]["pace"] == "slow", "the pace is for new walks")
    step(app, 0.4)
    step(app)
    expect(app.state["outcomes"] == ["clean", "clean", "smudge"], "a hurried step blots: %s" % str(app.state["outcomes"]))
    press(app.undo_button)
    expect(app.state["outcomes"] == ["clean", "clean"] and app.plate_count.text == "2 / 20", "undo lifts the last step")
    expect(Rules.steps(Progress.current_state(Progress.load_saved())) == 2, "and is saved")
    advance(app, 10.0)
    step(app)
    expect(app.state["outcomes"].back() == "clean", "a new beat after undo")
    for i in range(3):
        advance(app, 0.5)   # two taps never share a millisecond
        press(app.undo_button)
    expect(Rules.steps(app.state) == 0 and app.undo_button.disabled and app.chips.visible, "undone to a blank sheet")
    walk_to_end(app)
    expect(app.state["pace"] == "normal" and app.undo_button.disabled, "no undo after the end")
    advance(app, 2.0)
    await frames(3)
    press(app.step_button)
    expect(app.state["pace"] == "slow", "the next walk has the new pace")
    await free_app(app)


func _pages_and_back() -> void:
    wipe()
    var data: Dictionary = Progress.fresh()
    data = Gallery.finish(data, Gallery.replay(even_record(1, 20)))
    data["walk_number"] = 2
    Progress.save(data)
    var app: Control = await make_app(SIZE)
    for pair in [["help", app.help_button], ["menu", app.menu_button], ["gallery", app.gallery_button]]:
        var name_: String = pair[0]
        var opener: Button = pair[1]
        opener.grab_focus()
        press(opener)
        await frames(3)
        expect(app.pages.current == name_ and app.pages.visible and not app.stage.visible, name_ + " opens")
        press(app.pages.close_button)
        await frames()
        expect(not app.pages.is_open() and app.stage.visible, name_ + " closes")
        expect(app.get_viewport().gui_get_focus_owner() == opener, name_ + " gives the focus back")
        press(opener)
        await frames()
        app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
        await frames()
        expect(not app.pages.is_open(), name_ + ": Android back closes it")
    press(app.menu_button)
    await frames()
    press(button_named(app, "Language: English"))
    await frames()
    expect(app.pages.current == "language", "the language page opens")
    app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    await frames()
    expect(app.pages.current == "menu", "back leads to the menu")
    app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    await frames()
    expect(not app.pages.is_open(), "and then to the walk")
    press(app.gallery_button)
    await frames(3)
    press(button_named(app, _hung_name(app)))
    await frames(3)
    expect(app.pages.current == "painting", "a painting opens")
    app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    await frames()
    expect(app.pages.current == "gallery", "back leads to the gallery")
    press(app.pages.close_button)
    await frames()
    expect(not app.pages.is_open() and app.get_viewport().gui_get_focus_owner() == app.gallery_button, "focus back on Gallery")
    await free_app(app)


func _hung_name(app: Control) -> String:
    for control in controls(app.pages):
        if control is Button and control.accessibility_name.contains("Walk 1"):
            return control.accessibility_name
    return "no painting"


func _asking() -> void:
    wipe()
    var data: Dictionary = Progress.fresh()
    data = Gallery.finish(data, Gallery.replay(even_record(1, 20)))
    data["walk_number"] = 2
    Progress.save(data)
    var app: Control = await make_app(SIZE)
    press(app.menu_button)
    await frames()
    expect(button_named(app, "Start this walk again") == null, "no restart on a blank sheet")
    app.pages.close()
    step(app)
    step(app)
    press(app.menu_button)
    await frames()
    press(button_named(app, "Start this walk again"))
    await frames()
    expect(Rules.steps(app.state) == 2 and button_named(app, "Start again") != null, "restart asks first")
    press(button_named(app, "Keep it"))
    await frames()
    expect(Rules.steps(app.state) == 2 and button_named(app, "Start again") == null, "keep it keeps it")
    press(button_named(app, "Start this walk again"))
    await frames()
    press(button_named(app, "Start again"))
    await frames()
    expect(Rules.steps(app.state) == 0 and not app.pages.is_open() and app.data["walk_number"] == 2, "restart empties this sheet")
    expect(Progress.load_saved()["current"]["events"].is_empty(), "and is saved")
    press(app.gallery_button)
    await frames(3)
    press(button_named(app, _hung_name(app)))
    await frames(3)
    press(button_named(app, "Take this painting down"))
    await frames()
    expect(app.data["walks"].size() == 1 and button_named(app, "Take down") != null, "delete asks first")
    press(button_named(app, "Keep it"))
    await frames()
    expect(app.data["walks"].size() == 1, "keep it keeps the painting")
    press(button_named(app, "Take this painting down"))
    await frames()
    press(button_named(app, "Take down"))
    await frames(3)
    expect(app.data["walks"].is_empty() and app.pages.current == "gallery", "taken down, back in the gallery")
    expect(Progress.load_saved()["walks"].is_empty() and app.data["found"].size() == 1, "saved, and still found")
    await free_app(app)


func _settings_and_backup() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    press(app.menu_button)
    await frames()
    for text in ["Circle that shows the beat", "Sound", "Vibration", "High contrast", "Reduce motion", "150%", "Everyday"]:
        press(button_named(app, text))
        await frames(3)
    var want: Dictionary = {"circle": false, "sound": false, "vibration": false, "high_contrast": true, "reduce_motion": true,
        "text_scale": 1.5, "pace": "walking"}
    for key in want:
        expect(app.data["settings"][key] == want[key], "menu sets " + key)
    await free_app(app)
    app = await make_app(SIZE, {}, true)
    for key in want:
        expect(app.data["settings"][key] == want[key], "%s survives a restart" % key)
    expect(not app.step_button.guide and not app.sound.sound and not app.sheet.motion and app.state["pace"] == "walking", "and is used")
    for i in range(20):
        step(app, 0.8)
    clipboard[0] = ""
    press(app.menu_button)
    await frames()
    press(button_named(app, "Copy backup"))
    await frames(3)
    expect(clipboard[0].begins_with("SLOWSTEP1:"), "the backup is copied")
    var copied: String = clipboard[0]
    app.remove_walk(1)
    app.set_setting("text_scale", 1.0)
    await frames(3)
    clipboard[0] = "a shopping list"
    press(button_named(app, "Paste backup"))
    await frames()
    expect(button_named(app, "Replace") != null, "paste asks first")
    press(button_named(app, "Replace"))
    await frames(5)
    expect(app.data["walks"].is_empty() and app.data["settings"]["text_scale"] == 1.0, "other text changes nothing")
    clipboard[0] = copied
    press(button_named(app, "Paste backup"))
    await frames()
    press(button_named(app, "Replace"))
    await frames(5)
    expect(app.data["walks"].size() == 1 and app.data["settings"]["text_scale"] == 1.5, "the backup is back")
    expect(Progress.load_saved()["walks"].size() == 1, "and saved")
    expect(app.pages.current == "menu", "still in the menu")
    await free_app(app)


func _sound() -> void:
    wipe()
    var app: Control = await make_app(SIZE)
    app.set_setting("text_scale", 1.25)
    await frames(3)
    expect(app.sound.last_played == "", "nothing sounds before a touch")
    var playing: Callable = func() -> bool: return app.sound._voices.any(func(v: AudioStreamPlayer) -> bool: return v.playing)
    expect(not playing.call(), "no voice before a touch")
    press(app.step_button)
    expect(app.sound.last_played == "pluck", "a clear step plucks")
    advance(app, 0.4)
    press(app.step_button)
    expect(app.sound.last_played == "thud", "a blot thuds")
    await free_app(app)
    wipe()
    app = await make_app(SIZE, {"sound": false})
    var heard: Array = []
    for button in [app.step_button, app.undo_button, app.step_button, app.help_button]:
        press(button)
        heard.append(app.sound.last_played)
        advance(app, 1.8)
    press(app.pages.close_button)
    walk_to_end(app)
    heard.append(app.sound.last_played)
    advance(app, 2.0)
    await frames(3)
    press(app.step_button)
    heard.append(app.sound.last_played)
    expect(heard.all(func(s: String) -> bool: return s == ""), "sound off: nothing sounds %s" % str(heard))
    expect(not app.sound._voices.any(func(v: AudioStreamPlayer) -> bool: return v.playing), "sound off: no voice plays")
    await free_app(app)
