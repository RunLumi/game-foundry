extends "res://tests/base.gd"
## 500 random taps on whatever can be tapped, for one screen size. Not a test by itself: see the
## three test_monkey_*.gd, 1,500 taps in all.


func monkey(size: Vector2i, seed_value: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    wipe()
    var app: Control = await make_app(size)
    var broken: Dictionary = {}
    var finished: int = 0
    for i in range(500):
        var buttons: Array = controls(app).filter(func(c: Control) -> bool: return c is BaseButton and not c.disabled)
        expect(not buttons.is_empty(), "something can be tapped")
        if buttons.is_empty():
            break
        var button: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
        if buttons.has(app.step_button) and rng.randf() < 0.72:
            button = app.step_button
        var walks: int = app.data["walks"].size()
        press(button)
        if app.data["walks"].size() > walks:
            finished += 1
        advance(app, 1.8 if rng.randf() < 0.8 else rng.randf_range(0.05, 6.0))
        await process_frame
        var said: String = _wrong(app)
        if said != "" and not broken.has(said):
            broken[said] = i
    for said in broken:
        expect(false, "%s at tap %d: %s" % [str(size), broken[said], said])
    expect(finished > 0, "%s: at least one walk was finished" % str(size))
    checks += 500
    print("%s: %d walks finished" % [str(size), finished])
    await free_app(app)


func _wrong(app: Control) -> String:
    var open: bool = app.pages.is_open()
    if app.pages.visible != open or app.stage.visible == open:
        return "not exactly one of walk and page is shown"
    if Rules.steps(app.state) > int(app.state["target"]):
        return "more steps than the target"
    if Rules.is_started(app.state) and app.data["current"]["events"] != app.state["events"]:
        return "the walk on screen is not the one kept"
    var loaded: Dictionary = Progress.load_result()
    if loaded["recovered"]:
        return "the save is damaged"
    if FileAccess.file_exists(Progress.FILE_PATH):
        var held: Variant = Progress.validated(JSON.parse_string(JSON.stringify(app.data)))
        if JSON.stringify(loaded["data"], "", true) != JSON.stringify(held, "", true):
            return "the save does not load back equal"
    return ""
