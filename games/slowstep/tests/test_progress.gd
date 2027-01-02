extends "res://tests/base.gd"
## The save file and the backup text.


func run() -> void:
    _round_trip()
    _limit()
    _damaged_files()
    _bad_values()
    _failed_save()
    _backup()
    _fullest()
    finish("progress")


func canon(data: Dictionary) -> String:
    return JSON.stringify(Progress.validated(JSON.parse_string(JSON.stringify(data))), "", true)


func sample() -> Dictionary:
    var data: Dictionary = Progress.fresh()
    for key in {"pace": "walking", "text_scale": 1.5, "reduce_motion": true, "intro_seen": true, "high_contrast": true,
            "sound": false, "vibration": false, "circle": false, "lang": "de"}.keys():
        data["settings"][key] = {"pace": "walking", "text_scale": 1.5, "reduce_motion": true, "intro_seen": true,
            "high_contrast": true, "sound": false, "vibration": false, "circle": false, "lang": "de"}[key]
    for n in [1, 2]:
        data["walk_number"] = n
        data = Gallery.finish(data, Gallery.replay(even_record(n, 20)))
    data["walk_number"] = 3
    data["length"] = "long"
    data["current"] = even_record(3, 80, 12)
    data["current"]["events"].append({"k": "p", "t": 500.25})
    return data


func _round_trip() -> void:
    wipe()
    var first: Dictionary = Progress.load_result()
    expect(not first["recovered"] and first["data"]["walks"].is_empty(), "a first run is no recovery")
    var data: Dictionary = sample()
    expect(Progress.save(data), "saves")
    var loaded: Dictionary = Progress.load_result()
    expect(not loaded["recovered"] and canon(loaded["data"]) == canon(data), "round trip")
    for key in data["settings"]:
        expect(loaded["data"]["settings"][key] == data["settings"][key], "setting %s round trip" % key)
    expect(loaded["data"]["current"]["events"] == data["current"]["events"] and loaded["data"]["length"] == "long", "current walk round trip")
    expect(loaded["data"]["found"] == data["found"] and data["found"].size() == 2, "pictures found round trip")
    var trimmed: Dictionary = Gallery.remove(loaded["data"], 2)
    Progress.save(trimmed)
    loaded = Progress.load_result()
    expect(loaded["data"]["walks"].size() == 1 and loaded["data"]["found"].size() == 2, "a deleted painting stays found")


func _limit() -> void:
    var data: Dictionary = Progress.fresh()
    var state: Dictionary = Gallery.replay(even_record(1, 20))
    for n in range(1, 66):
        data["walk_number"] = n
        data = Gallery.finish(data, state)
    expect(data["walks"].size() == 60 and data["walks"][0]["n"] == 6 and data["walks"][59]["n"] == 65, "the newest 60 are kept")
    expect(Gallery.finish(data, state)["walks"].size() == 60, "a walk hangs once")
    data["walk_number"] = 66
    var unfinished: Dictionary = Gallery.replay(even_record(66, 20, 19))
    expect(Gallery.finish(data, unfinished)["walks"][59]["n"] == 65, "an unfinished walk does not hang")
    var many: Array = []
    for n in range(1, 71):
        many.append(even_record(n, 20))
    expect(Progress.validated({"version": 2, "walks": many})["walks"].size() == 60, "a file with 70 walks keeps 60")


func _damaged_files() -> void:
    for text in ["", "{", "[1,2]", "null", "7", "\"x\"", "{}", "{\"version\":3}", "{\"version\":\"2\"}",
            "{\"version\":1,\"seed\":\"a\"}", "\u0000\u0001"]:
        wipe()
        write_file(Progress.FILE_PATH, text)
        var loaded: Dictionary = Progress.load_result()
        expect(loaded["recovered"] and loaded["data"] == Progress.fresh(), "damaged file %s: fresh and said so" % text.c_escape())


func _bad_values() -> void:
    wipe()
    var good: Dictionary = even_record(2, 20)
    var bad: Array = [null, 5, "walk", {}, even_record(3, 20)]
    bad[4]["events"][3]["t"] = 0.5
    for change in [["n", 0], ["n", 1.5], ["seed", -1], ["seed", 1000000], ["pace", "run"], ["target", 0], ["target", 201],
            ["events", {}], ["events", [{"k": "q", "t": 1.0}]], ["events", [{"k": "s", "t": "1"}]], ["rules", 3]]:
        var record: Dictionary = even_record(4, 20)
        record[change[0]] = change[1]
        bad.append(record)
    var data: Dictionary = Progress.validated({"version": 2, "walk_number": -5, "length": "huge",
        "settings": {"pace": 3, "text_scale": 9.0, "sound": "yes", "lang": "xx", "circle": 0},
        "found": [1, 1, -1, 24, 2.5, "3", 7], "current": 12, "walks": bad + [good, good]})
    expect(data["walks"].size() == 1 and data["walks"][0]["n"] == 2, "only the good walk survives, once (%d)" % data["walks"].size())
    expect(data["settings"] == Progress.default_settings(), "bad settings take their defaults")
    expect(data["length"] == "short" and data["walk_number"] == 2, "bad length and number are replaced")
    var found: Array = Gallery.with_found([1, 7], Painting.index_for(int(good["seed"])))
    expect(data["found"] == found, "only real pictures are found: %s" % str(data["found"]))
    expect(data["current"]["n"] == 2 and data["current"]["events"].is_empty(), "a bad current walk becomes a blank sheet")


func _failed_save() -> void:
    wipe()
    var data: Dictionary = sample()
    Progress.save(data)
    var block: String = ProjectSettings.globalize_path(Progress.FILE_PATH + ".tmp")
    DirAccess.make_dir_absolute(block)
    Engine.print_error_messages = false
    var ok: bool = Progress.save(Progress.fresh())
    Engine.print_error_messages = true
    DirAccess.remove_absolute(block)
    expect(not ok, "a save that cannot be written says so")
    expect(canon(Progress.load_saved()) == canon(data), "and keeps the last good file")


func _backup() -> void:
    var data: Dictionary = sample()
    var text: String = Progress.to_backup(data)
    expect(text.begins_with("SLOWSTEP1:"), "the backup says what it is")
    expect(canon(Progress.from_backup(text)) == canon(data), "backup round trip")
    expect(canon(Progress.from_backup("  \n" + text + "\n ")) == canon(data), "spaces round it do no harm")
    var wrapped: String = "\n".join(PackedStringArray([text.substr(0, 40), text.substr(40)]))
    expect(canon(Progress.from_backup(wrapped)) == canon(data), "nor a wrapped line")
    var parts: PackedStringArray = text.split(":")
    var foreign: String = Marshalls.raw_to_base64("[1,2,3]".to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))
    var bad: Array = ["", "hello", "SLOWSTEP1:", "SLOWSTEP1:10", "SLOWSTEP1:10:", "SLOWSTEP1:x:AAAA", "SLOWSTEP1:-1:AAAA",
        "SLOWSTEP1:1:AAAA", "SLOWSTEP1:999999999:AAAA", "SLOWSTEP1:10:!!!!", "SLOWSTEP1:10:QUJDREVGR0hJSg==", "SUDOKU1:" + parts[1] + ":" + parts[2],
        parts[1] + ":" + parts[2], "SLOWSTEP1:7:" + foreign, "SLOWSTEP1:%d:%s" % [int(parts[1]) + 5, parts[2]],
        text.substr(0, text.length() / 2), text + ":extra", JSON.stringify(data)]
    # The engine itself complains about bytes that are not what they say; that is expected here.
    Engine.print_error_messages = false
    var taken: Array = []
    for i in range(bad.size()):
        if not Progress.from_backup(bad[i]).is_empty():
            taken.append(bad[i].substr(0, 40))
    Engine.print_error_messages = true
    expect(taken.is_empty(), "damaged and foreign text is refused: %s" % str(taken))


func _fullest() -> void:
    wipe()
    var data: Dictionary = Progress.fresh()
    var gaps: Array = []
    gaps.resize(79)
    gaps.fill(1.8)
    for n in range(1, 61):
        var events: Array = []
        var t: int = 100000000
        for i in range(80):
            t += 1801
            events.append({"k": "s", "t": t / 1000.0})
            if i < 79:
                events.append({"k": "p", "t": (t + 1) / 1000.0})
        data["walks"].append({"n": n, "seed": Rules.seed_for_walk(n), "pace": "slow", "target": 80, "rules": 2, "events": events})
    data["walk_number"] = 61
    data["current"] = even_record(61, 80, 79)
    var text: String = Progress.to_backup(data)
    expect(text.length() < Progress.BACKUP_MOST, "the fullest backup is a reasonable text (%d letters)" % text.length())
    var started: int = Time.get_ticks_msec()
    var back: Dictionary = Progress.from_backup(text)
    print("restoring 60 walks of 80 took %d ms" % (Time.get_ticks_msec() - started))
    expect(not back.is_empty() and back["walks"].size() == 60 and back["found"].size() == 24, "the fullest save restores")
    expect(Progress.save(back), "and saves")
    var loaded: Dictionary = Progress.load_result()
    expect(not loaded["recovered"] and loaded["data"]["walks"].size() == 60, "and loads")
    expect(loaded["data"]["walks"][59]["events"] == data["walks"][59]["events"], "with every time exact")
