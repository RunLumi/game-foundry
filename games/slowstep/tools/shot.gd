extends SceneTree
## Saves pictures of the real game. Needs a window, so not headless:
##   godot --path . --windowed --resolution 414x896 --script res://tools/shot.gd -- <folder> <w>x<h> [scale] state=name ...
## States: [lang+][large+][contrast+]new | walk<picture>-<steps>-<target>[-1: no slips] | help | menu | language | gallery | painting
const Rules = preload("res://scripts/slowstep_rules.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Progress = preload("res://scripts/progress.gd")


func _initialize() -> void:
    _run.call_deferred()


## Step times with a few human slips, always the same.
static func events(steps: int, slips: bool) -> Array:
    var out: Array = []
    var t: float = 1.0
    for i in range(steps):
        out.append({"k": "s", "t": t})
        var gap: float = 1.9 + 0.1 * (i % 3)
        if slips and i % 23 == 11:
            gap = 0.7
        elif slips and i % 17 == 5:
            gap = 3.4
        t = snappedf(t + gap, 0.001)
    return out


static func number_for(picture: int, past: int = 0) -> int:
    var n: int = past + 1
    while posmod(Rules.seed_for_walk(n), 24) != picture:
        n += 1
    return n


static func record(n: int, steps: int, target: int, slips: bool) -> Dictionary:
    return {"n": n, "seed": Rules.seed_for_walk(n), "pace": "normal", "target": target, "rules": 2, "events": events(steps, slips)}


func _run() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    var size: PackedStringArray = args[1].split("x")
    var factor: float = float(args[2])
    for request in args.slice(3):
        var pair: PackedStringArray = request.split("=")
        var vp := SubViewport.new()
        vp.size = Vector2i(Vector2(float(size[0]), float(size[1])) * factor)
        vp.size_2d_override = Vector2i(int(size[0]), int(size[1]))
        vp.size_2d_override_stretch = true
        vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        root.add_child(vp)
        _prepare(pair[0])
        var app: Control = load("res://scenes/main.tscn").instantiate()
        vp.add_child(app)
        for i in 4:
            await process_frame
        await _show(app, pair[0].split("+")[-1])
        for i in 4:
            await process_frame
        await create_timer(0.3).timeout
        await RenderingServer.frame_post_draw
        vp.get_texture().get_image().save_png(args[0].path_join(pair[1] + ".png"))
        vp.queue_free()
        await process_frame
    quit(0)


func _prepare(request: String) -> void:
    var data: Dictionary = Progress.fresh()
    var words: PackedStringArray = request.split("+")
    for word in words.slice(0, -1):
        match word:
            "large":
                data["settings"]["text_scale"] = 1.5
            "contrast":
                data["settings"]["high_contrast"] = true
            _:
                data["settings"]["lang"] = word
    var last: String = words[-1]
    if last != "new":
        data["settings"]["intro_seen"] = true
    if last.begins_with("walk"):
        var numbers: PackedStringArray = last.trim_prefix("walk").split("-")
        var n: int = number_for(int(numbers[0]))
        data["walk_number"] = n
        data["length"] = Rules.length_for_target(int(numbers[2]))
        data["current"] = record(n, int(numbers[1]), int(numbers[2]), numbers.size() < 4)
    elif last in ["gallery", "painting"]:
        var n: int = 0
        for picture in [13, 20, 4, 9, 18, 5, 21, 10]:
            n = number_for(picture, n)
            data["walks"].append(record(n, 40, 40, picture % 3 == 0))
        data["walk_number"] = n + 1
    Progress.save(data)


func _show(app: Control, last: String) -> void:
    if last in ["help", "menu", "language", "gallery"]:
        app._open(last)
    elif last == "painting":
        app._open("gallery")
        app.pages.painting = int(app.data["walks"].back()["n"])
        app.pages.open("painting")
    elif last.begins_with("walk") and not Rules.is_done(app.state) and Rules.steps(app.state) > 0:
        # As if the last step had been a moment ago: the circle is three quarters closed.
        app.state["last_step_t"] = app._now() - 0.9
        app.set_process(false)
        app._refresh()
