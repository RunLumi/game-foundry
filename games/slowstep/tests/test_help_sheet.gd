extends "res://tests/base.gd"
## "?" explains every mark and icon, and the walk itself asks for little reading.

const Words = preload("res://scripts/words.gd")
const MOST_WORDS: int = 12


func run() -> void:
    await _help()
    await _budget()
    finish("help sheet")


func _help() -> void:
    wipe()
    var app: Control = await make_app(Vector2i(375, 667))
    expect(app.help_button.is_visible_in_tree() and app.help_button.accessibility_name == "Help", "\"?\" is on the page")
    expect(app.help_button.sign_ == "help" and app.help_button.size.x >= 44.0 and app.help_button.size.y >= 44.0, "round sign of at least 44 px")
    step(app)
    expect(app.help_button.is_visible_in_tree(), "still there during a walk")
    app.help_button.grab_focus()
    press(app.help_button)
    await frames(3)
    expect(app.pages.current == "help", "\"?\" opens help")
    var drawn: Array = []
    var empty: int = 0
    for control in controls(app.pages):
        for link in control.draw.get_connections():
            var bound: Array = link["callable"].get_bound_arguments()
            if bound.size() == 2 and bound[1] is String:
                drawn.append(bound[1])
                var beside: Array = control.get_parent().get_children().filter(func(c: Node) -> bool: return c is Label and c.text != "")
                if beside.is_empty():
                    empty += 1
    for mark in ["circle", "clear", "pale", "blot", "undo", "gallery", "pause"]:
        expect(drawn.has(mark), "help draws and explains " + mark)
    expect(empty == 0, "every drawing has words beside it")
    press(app.pages.close_button)
    await frames(2)
    expect(not app.pages.is_open() and app.step_button.is_visible_in_tree(), "one tap goes back to the walk")
    expect(app.get_viewport().gui_get_focus_owner() == app.help_button, "focus back on \"?\"")
    await free_app(app)


func _words(app: Control, state: String) -> void:
    var words: Array = []
    var letters := RegEx.create_from_string("\\p{L}")
    for control in controls(app.stage):
        if control is Label and control.get_parent() != app.step_button:
            for word in control.text.split(" ", false):
                if letters.search(word) != null:
                    words.append(word)
    expect(words.size() <= MOST_WORDS, "%s: %d words on the page: %s" % [state, words.size(), " ".join(PackedStringArray(words))])


func _budget() -> void:
    wipe()
    var app: Control = await make_app(Vector2i(414, 896))
    _words(app, "first start")
    for n in range(1, 25):
        app.data["walk_number"] = n
        app.data["settings"]["intro_seen"] = true
        app.restart_walk()
        _words(app, "blank sheet %d" % n)
        step(app)
        _words(app, "teaching, picture %d" % n)
        for i in range(6):
            step(app)
        for reason in ["fast", "uneven", "late"]:
            app.why = reason
            app._refresh()
            _words(app, reason)
        app.why = ""
        for index in range(Rules.PROMPT_COUNT):
            app.state["prompt"] = {"index": index, "until": 1.0e12}
            app._refresh()
            _words(app, "prompt %d" % index)
    walk_to_end(app)
    _words(app, "finished")
    await free_app(app)
    wipe()
    write_file(Progress.FILE_PATH, "{")
    app = await make_app(Vector2i(414, 896), {}, true)
    app.data["settings"]["lang"] = "en"
    app.dress()
    await frames(2)
    _words(app, "damaged save")
    await free_app(app)
