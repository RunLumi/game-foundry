extends SceneTree

const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Save = preload("res://scripts/local_store.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
var checks := 0
var failures := 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if FileAccess.file_exists(Save.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SAVE_PATH))
    DailyBoard.clear_all()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["mode"] == "levels", "first launch shows Levels")
    expect(app.board.shape.size() >= 3, "original shape shown")
    expect(app.cut_button.custom_minimum_size.y >= 48.0, "large cut button")
    expect(not app.cut_button.disabled and app.next_button.disabled, "first round ready")
    app._switch_mode("practice")
    var square := PackedVector2Array([
        Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
        Vector2(0.5, 0.5), Vector2(-0.5, 0.5)
    ])
    app.board.set_round(square)
    app._refresh()
    expect(app.status_label.text == "Almost even.", "practice shows a non-numeric close cue")
    var tap_a: Vector2 = app.board.size * 0.5 + Vector2(0.0, -app.board._scale() * 0.25)
    app.board._set_from_pointer(tap_a)
    expect(absf(app.board.offset + 0.25) < 0.001, "tap position places the cut line")
    expect(app.status_label.text == "The lower piece is larger.", "practice names the larger piece when the lower one is larger")
    var tap_b: Vector2 = app.board.size * 0.5 + Vector2(0.0, app.board._scale() * 0.25)
    app.board._set_from_pointer(tap_b)
    expect(app.status_label.text == "The upper piece is larger.", "practice names the larger piece when the upper one is larger")
    app.board._set_from_pointer(app.board.size * 0.5)
    expect(absf(app.board.offset) < 0.001, "hint checks restore the default aim")
    var seed: int = Model.current_seed(app.state)
    app._rotate(10.0)
    expect(absf(app.board.angle_degrees - 10.0) < 0.001, "turn control changes aim")
    app._move(0.03)
    expect(absf(app.board.offset - 0.03) < 0.001, "move control changes aim")
    app._cut_shape()
    expect(Model.revealed(app.state) and app.board.revealed, "cut reveals score")
    expect(app.cut_button.disabled and not app.next_button.disabled, "cut locks first result")
    expect(FileAccess.file_exists(Save.SAVE_PATH), "result saved")
    app._retry_shape()
    expect(not Model.revealed(app.state) and Model.current_seed(app.state) == seed, "retry same shape")
    app._cut_shape()
    app._next_shape()
    expect(not Model.revealed(app.state), "next practice shape ready")
    app._switch_mode("daily")
    expect(app.state["mode"] == "daily", "daily tab switches")
    expect(app.retry_button.disabled, "daily retry disabled")
    expect(app.status_label.text == "The first cut counts.", "daily remains a blind first cut: no rule under the board")
    app._cut_shape()
    expect(app.state["daily_percents"].size() == 1, "daily result stored")
    app._next_shape()
    expect(app.state["daily_index"] == 1 and not Model.revealed(app.state), "daily round two ready")

    app._switch_mode("levels")
    expect(app.state["mode"] == "levels", "levels tab switches")
    expect(app.board.shape.size() == Factory.make_level(0).size(), "level one loads its outline")
    expect(not Model.can_go_back(app.state), "first level has no previous (no Previous key; the map replaces it)")
    expect(app.next_button.disabled and app.retry_button.disabled, "next and retry stay locked before a cut")
    expect(app.status_label.text == "Adjust the line, or press Cut.", "levels after a mode switch: the example stroke has gone")
    # The headline claims a ready cut only when the line crosses the shape (the game's own geometry).
    app.board.offset = 5.0
    app._update_aim_feedback()
    expect(not app.board.measure().get("valid", false) and app.status_label.text == "The line misses the paper.",
        "a line that misses the shape is reported as missing the paper")
    var reference: Dictionary = Factory.reference_solution(0)
    app.board.angle_degrees = reference["angle"]
    app.board.offset = reference["offset"]
    app._update_aim_feedback()
    expect(app.board.measure().get("valid", false) and app.status_label.text != "The line misses the paper.",
        "a line that crosses the shape is not reported as missing")
    expect(app.result_label.text == Words.range_line(Model.current_target(app.state)),
        "the target range shows under the board")
    app._cut_shape()
    expect(Model.level_passed(app.state, 0), "reachable reference cut passes level one")
    expect(not app.next_button.disabled and app.next_button.text == "Next", "next unlocks after a pass")
    app._next_shape()
    expect(app.state["level_index"] == 1 and not Model.revealed(app.state), "level two opens")
    expect(app.board.shape.size() == Factory.make_level(1).size(), "level two outline")
    app.open_level(0)
    expect(app.state["level_index"] == 0 and Model.level_passed(app.state, 0), "reopening level one from the map keeps progress")
    _check_judging(app)
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Save.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SAVE_PATH))
    print("Good Eye scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


## One-decimal judging (main.gd rounds each cut to 0.1). A cut passes exactly when the share it
## shows is inside the range shown for its board, and an even cut says so.
func _verdict(level: int, percent: float) -> bool:
    var state: Dictionary = Model.fresh("2026-01-01", 1)
    state["mode"] = "levels"
    state["level_index"] = level
    Model.record_cut(state, percent)
    return Model.level_passed(state, level)


func _check_judging(app: Node) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261231
    var edges := 0
    for level in range(Factory.COUNT):
        var target: float = Model.target_for(level)
        for edge in [50.0 - target, 50.0 + target]:
            var cut := roundf(edge * 10.0) / 10.0
            if absf(cut - edge) < 0.000001:
                edges += 1
                expect(_verdict(level, cut), "board %d: the shown edge %.1f passes" % [level + 1, cut])
    expect(edges > 0, "some boards have a one-decimal edge to test (%d)" % edges)
    var mismatches := 0
    for i in range(2000):
        var level := rng.randi_range(0, Factory.COUNT - 1)
        var cut := roundf(rng.randf_range(0.0, 100.0) * 10.0) / 10.0
        var shown := ("%.1f" % absf(50.0 - cut)).to_float()
        if (shown <= Model.target_for(level)) != _verdict(level, cut):
            mismatches += 1
    expect(mismatches == 0, "2,000 seeded cuts: shown error within the target exactly when passed (%d mismatches)" % mismatches)
    app._switch_mode("practice")
    app.board.set_round(PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]))
    app.board.set_line(0.0, 0.0)
    app._refresh()
    expect(app.board.accessibility_description == I18n.t("Draw a line across the paper, or use the keys below. Nothing is cut until you press Cut."),
        "before a cut the page gives the drawing instruction")
    app._cut_shape()
    expect(app.status_label.text == "Almost even.", "an even cut (50.0) says Almost even (got \"%s\")" % app.status_label.text)
    expect(app.board.accessibility_description == "50.0% / 50.0%. Almost even.",
        "after a cut the description gives both shares and the larger side (%s)" % app.board.accessibility_description)
