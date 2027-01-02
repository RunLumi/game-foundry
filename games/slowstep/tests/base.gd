extends SceneTree
## Shared by the Slowstep tests: counting, clean saves, the real scene in a SubViewport and the
## game's clock. A script error anywhere counts as a failure.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Painting = preload("res://scripts/painting.gd")
const GATE_PATH: String = "user://foundry_review_gate.json"


class ErrorCatch extends Logger:
    var errors: Array = []

    func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
            _notify: bool, error_type: int, _traces: Array) -> void:
        if error_type == Logger.ERROR_TYPE_SCRIPT:
            errors.append("%s:%d %s %s" % [file, line, code, rationale])


var checks: int = 0
var failures: int = 0
var catcher := ErrorCatch.new()
var clipboard: Array = [""]


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 60:
            push_error("FAIL: " + what)


func _initialize() -> void:
    OS.add_logger(catcher)
    wipe()
    _start.call_deferred()


func _start() -> void:
    await run()


## Each test overrides this and ends with finish("name").
func run() -> void:
    pass


func finish(name_: String) -> void:
    for error in catcher.errors.slice(0, 10):
        expect(false, "script error: " + str(error))
    wipe()
    # Let the audio server let go of the last sounds, or they count as leaked at exit.
    await create_timer(0.5).timeout
    OS.remove_logger(catcher)
    print("Slowstep %s: %d checks, %d failures" % [name_, checks, failures])
    quit(0 if failures == 0 else 1)


func wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.LEGACY_PATH, GATE_PATH]:
        for file in [path, path + ".tmp"]:
            if FileAccess.file_exists(file):
                DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


func write_file(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func frames(count: int = 2) -> void:
    for i in range(count):
        await process_frame


## The real scene. `settings` are merged into the save on disk first; the language is English.
## With `keep` the save file is left exactly as it is.
func make_app(size: Vector2i, settings: Dictionary = {}, keep: bool = false) -> Control:
    if not keep:
        var data: Dictionary = Progress.load_saved()
        data["settings"]["lang"] = "en"
        data["settings"].merge(settings, true)
        Progress.save(data)
    var viewport := SubViewport.new()
    viewport.size = size
    viewport.gui_embed_subwindows = true
    root.add_child(viewport)
    var app: Control = load("res://scenes/main.tscn").instantiate()
    viewport.add_child(app)
    app.pages.clip_read = func() -> String: return clipboard[0]
    app.pages.clip_write = func(text: String) -> void: clipboard[0] = text
    await frames(4)
    return app


func free_app(app: Control) -> void:
    app.get_viewport().queue_free()
    await frames(3)


## Moves the game's clock forward.
func advance(app: Control, seconds: float) -> void:
    app._clock_base_ms += roundi(seconds * 1000.0)


## A press through the button's own signals. Refuses hidden and disabled buttons, like a finger.
func press(button: BaseButton) -> bool:
    if button == null or not button.is_visible_in_tree() or button.disabled:
        expect(false, "cannot press %s" % ("a missing button" if button == null else str(button.get_path())))
        return false
    if button is CheckButton:
        button.button_pressed = not button.button_pressed
    else:
        button.pressed.emit()
    return true


## A real finger, down and up in the middle of the control. A phone sends each of them twice: as the mouse
## event that Godot makes of it, and as the touch itself. A button may answer only once.
func touch(control: Control) -> void:
    var at: Vector2 = control.get_global_rect().get_center()
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.device = InputEvent.DEVICE_ID_EMULATION
        event.button_index = MOUSE_BUTTON_LEFT
        event.position = at
        event.global_position = at
        event.pressed = down
        control.get_viewport().push_input(event, true)
        var finger := InputEventScreenTouch.new()
        finger.position = at
        finger.pressed = down
        control.get_viewport().push_input(finger, true)


func controls(node: Node, out: Array = []) -> Array:
    if node is Control:
        if not (node as Control).is_visible_in_tree():
            return out
        out.append(node)
    for child in node.get_children():
        controls(child, out)
    return out


func button_named(app: Control, text: String) -> Button:
    for control in controls(app):
        if control is Button and ((control as Button).text == text or control.accessibility_name == text):
            return control
    return null


## Step, then wait `gap` seconds before the next one.
func step(app: Control, gap: float = 1.8) -> void:
    press(app.step_button)
    advance(app, gap)


func walk_to_end(app: Control) -> void:
    var guard: int = 0
    while not Rules.is_done(app.state) and guard < 250:
        guard += 1
        step(app)


## Step times for records: the first at 1 s, then one for each gap, in whole milliseconds.
static func step_events(gaps: Array) -> Array:
    var t: int = 1000
    var out: Array = [{"k": "s", "t": t / 1000.0}]
    for gap in gaps:
        t += roundi(float(gap) * 1000.0)
        out.append({"k": "s", "t": t / 1000.0})
    return out


static func even_record(n: int, target: int, steps: int = -1, pace: String = "normal") -> Dictionary:
    var gaps: Array = []
    gaps.resize((target if steps < 0 else steps) - 1)
    gaps.fill(1.8)
    return {"n": n, "seed": Rules.seed_for_walk(n), "pace": pace, "target": target, "rules": 2,
        "events": step_events(gaps)}
