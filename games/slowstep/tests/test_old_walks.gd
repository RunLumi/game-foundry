extends "res://tests/base.gd"
## Walks and saves of 1.0 (to 1.0.2): the same steps give the same ink, and nothing is lost.


## 1.0.2, copied from its slowstep_rules.gd: outcomes of an event log, and where the app was left.
func oracle(pace: String, events: Array) -> Dictionary:
    var high: float = 3.6 if pace == "slow" else 2.5
    var outcomes: Array = []
    var left: Array = []
    var last: float = -1.0
    var previous: float = -1.0
    for event in events:
        if event["k"] == "a":
            left.append(outcomes.size())
            last = -1.0
            previous = -1.0
            continue
        var interval: float = -1.0 if last < 0.0 else float(event["t"]) - last
        var outcome: String = "clean"
        if interval >= 0.0:
            if interval < 1.2 or (previous >= 0.0 and absf(interval - previous) > 0.4):
                outcome = "smudge"
            elif interval > high:
                outcome = "loose"
        outcomes.append(outcome)
        previous = interval
        last = event["t"]
    return {"outcomes": outcomes, "left": left}


func old_record(rng: RandomNumberGenerator, n: int, pace: String, target: int, steps: int) -> Dictionary:
    var events: Array = []
    var ms: int = 2000
    var done: int = 0
    var usual: int = 1900
    while done < steps:
        var roll: float = rng.randf()
        if roll < 0.06:
            ms += rng.randi_range(500, 20000)
            events.append({"k": "a", "t": ms / 1000.0})
            continue
        var gap: int = usual + rng.randi_range(-150, 150)
        if roll < 0.2:
            gap = [300, 1199, 1200, 2500, 2501, 3600, 3601, 6000][rng.randi_range(0, 7)]
        ms += gap
        events.append({"k": "s", "t": ms / 1000.0})
        done += 1
    return {"n": n, "seed": Rules.seed_for_walk(n), "pace": pace, "target": target, "events": events}


func run() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 102
    _same_ink(rng)
    await _old_save(rng)
    await _old_first_file(rng)
    finish("old walks")


func _same_ink(rng: RandomNumberGenerator) -> void:
    var wrong: int = 0
    var left_wrong: int = 0
    for n in range(1, 121):
        var target: int = [20, 40, 80][n % 3]
        var record: Dictionary = old_record(rng, n, ["normal", "slow"][n % 2], target, target if n % 4 else target / 2)
        var want: Dictionary = oracle(record["pace"], record["events"])
        var got: Dictionary = Gallery.replay(record)
        if got.is_empty() or got["outcomes"] != want["outcomes"]:
            wrong += 1
        elif got["extra_blots"] != want["left"]:
            left_wrong += 1
    expect(wrong == 0, "%d of 120 walks of 1.0 ink differently" % wrong)
    expect(left_wrong == 0, "%d of 120 walks of 1.0 lose the marks for leaving the app" % left_wrong)


func _old_save(rng: RandomNumberGenerator) -> void:
    wipe()
    var walks: Array = [old_record(rng, 1, "normal", 40, 40), old_record(rng, 2, "slow", 20, 20), old_record(rng, 4, "normal", 80, 80)]
    var current: Dictionary = old_record(rng, 5, "normal", 40, 13)
    var old: Dictionary = {"version": 2,
        "settings": {"pace": "slow", "text_scale": 1.25, "reduce_motion": true, "intro_seen": true, "high_contrast": true},
        "length": "medium", "walk_number": 5, "heavy_walks": 2, "current": current, "walks": walks}
    write_file(Progress.FILE_PATH, JSON.stringify(old))
    var loaded: Dictionary = Progress.load_result()
    expect(not loaded["recovered"], "a 1.0.2 save is not damaged")
    var data: Dictionary = loaded["data"]
    for key in old["settings"]:
        expect(str(data["settings"][key]) == str(old["settings"][key]), "setting %s kept" % key)
    expect(data["settings"]["sound"] and data["settings"]["vibration"] and data["settings"]["circle"]
        and data["settings"]["lang"] == "", "new settings take their defaults")
    expect(data["length"] == "medium" and data["walk_number"] == 5, "length and walk number kept")
    expect(data["walks"].size() == 3, "all finished walks kept")
    for i in range(mini(3, data["walks"].size())):
        var kept: Dictionary = data["walks"][i]
        expect(kept["events"] == walks[i]["events"] and kept["n"] == walks[i]["n"] and kept["rules"] == 1,
            "walk %d kept as it was, under rule set 1" % walks[i]["n"])
    expect(data["current"]["events"] == current["events"], "the unfinished walk is kept")
    var found: Array = []
    for record in walks:
        found = Gallery.with_found(found, Painting.index_for(int(record["seed"])))
    expect(data["found"] == found, "pictures found are filled from finished walks")

    var app: Control = await make_app(Vector2i(414, 896), {}, true)
    var want: Dictionary = oracle("normal", current["events"])
    expect(app.state["outcomes"] == want["outcomes"] and app.state["born"] == 1, "the steps of the walk stay as they were")
    expect(app.state["rules"] == 2, "and it goes on under the rules of today")
    expect(app.state["events"].back()["k"] == "n" and app.state["last_step_t"] < 0.0, "with a new beat")
    press(app.gallery_button)
    await frames(3)
    var hung: int = 0
    for control in controls(app.pages):
        if control is Button and control.accessibility_name.contains("Walk "):
            hung += 1
    expect(app.pages.current == "gallery" and hung == 3, "the gallery opens with three paintings (%d)" % hung)
    app.pages.painting = 4
    app.pages.open("painting")
    await frames(3)
    expect(app.pages.current == "painting", "an old painting opens")
    app.pages.close()
    await frames(2)
    advance(app, 5.0)
    walk_to_end(app)
    await frames(2)
    var saved: Dictionary = Progress.load_saved()
    expect(saved["walks"].size() == 4 and saved["walks"][3]["n"] == 5 and saved["walks"][3]["rules"] == 1, "the old walk is finished and hung")
    for i in range(3):
        expect(saved["walks"][i]["events"] == walks[i]["events"], "old walk unchanged after saving")
    await free_app(app)

    wipe()
    old["current"] = {"n": 5, "seed": Rules.seed_for_walk(5), "pace": "normal", "target": 40, "events": []}
    write_file(Progress.FILE_PATH, JSON.stringify(old))
    app = await make_app(Vector2i(414, 896), {}, true)
    expect(app.state["rules"] == 2 and Rules.steps(app.state) == 0, "a blank sheet of 1.0 plays by the new rules")
    expect(app.state["target"] == 40 and app.state["pace"] == "slow", "with the chosen length and pace")
    await free_app(app)


## The first file of all, version 1 under its old name.
func _old_first_file(rng: RandomNumberGenerator) -> void:
    wipe()
    var walk: Dictionary = old_record(rng, 1, "slow", 80, 31)
    write_file(Progress.LEGACY_PATH, JSON.stringify({"version": 1, "pace": "slow", "seed": walk["seed"], "target": 80, "events": walk["events"]}))
    var loaded: Dictionary = Progress.load_result()
    var data: Dictionary = loaded["data"]
    expect(not loaded["recovered"] and data["current"]["events"] == walk["events"], "a version 1 walk is kept")
    expect(data["settings"]["pace"] == "slow" and data["length"] == "long", "with its pace and length")
    var app: Control = await make_app(Vector2i(414, 896), {}, true)
    expect(Rules.steps(app.state) == 31, "and goes on")
    press(app.gallery_button)
    await frames(3)
    expect(app.pages.current == "gallery", "the gallery opens")
    await free_app(app)
    var after: Dictionary = Progress.load_saved()
    expect(FileAccess.file_exists(Progress.FILE_PATH) and not FileAccess.file_exists(Progress.LEGACY_PATH), "moved to the new file")
    expect(Rules.steps(Progress.current_state(after)) == 31, "still 31 steps")
