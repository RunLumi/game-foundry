extends SceneTree

const EyeLog = preload("res://scripts/eye_log.gd")

var checks := 0
var failures := 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)

## A flat cut at angle 0 (part A is the lower piece): lean is the signed points.
func flat_cut(key: String, lean: float) -> Dictionary:
    return EyeLog.entry(key, 50.0 + lean, 0.0)

func steep_cut(key: String, lean: float) -> Dictionary:
    return EyeLog.entry(key, 50.0 - lean, 70.0)

func write_raw(text: String) -> void:
    var file := FileAccess.open(EyeLog.PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()

func valid_cut(cut: Dictionary) -> bool:
    var error: float = float(cut["e"])
    var signed: float = float(cut["s"])
    return typeof(cut["k"]) == TYPE_STRING and error >= 0.0 and error <= 50.0 \
        and (cut["a"] == "flat" or cut["a"] == "steep") and absf(signed) <= 50.0

func _initialize() -> void:
    EyeLog.clear_all()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261231

    # True lean +2 and -2 on the flat axis, noise SD 1.0, 20 cuts.
    for true_lean in [2.0, -2.0]:
        EyeLog.clear_all()
        for i in range(20):
            EyeLog.add(flat_cut("flat-%d" % i, true_lean + rng.randfn(0.0, 1.0)))
        var found: float = EyeLog.lean(EyeLog.read(), "flat")
        expect(signf(found) == signf(true_lean) and absf(found - true_lean) <= 0.8,
            "flat lean %.1f found as %.2f" % [true_lean, found])

    EyeLog.clear_all()
    for i in range(20):
        EyeLog.add(steep_cut("steep-%d" % i, 2.0 + rng.randfn(0.0, 1.0)))
    var steep_found: float = EyeLog.lean(EyeLog.read(), "steep")
    expect(steep_found > 0.0 and absf(steep_found - 2.0) <= 0.8, "steep lean +2 found as %.2f" % steep_found)

    # Nine cuts are not enough to claim a lean.
    EyeLog.clear_all()
    for i in range(9):
        EyeLog.add(flat_cut("few-%d" % i, 2.0))
    expect(EyeLog.lean(EyeLog.read(), "flat") == 0.0, "nine cuts give no lean")

    # Symmetric data with mean exactly zero gives no lean.
    EyeLog.clear_all()
    for i in range(20):
        EyeLog.add(flat_cut("even-%d" % i, 1.0 if i % 2 == 0 else -1.0))
    expect(EyeLog.lean(EyeLog.read(), "flat") == 0.0, "no lean with mean zero")

    # Repeated key is ignored.
    EyeLog.clear_all()
    expect(EyeLog.add(flat_cut("same", 1.0)), "first add accepted")
    expect(not EyeLog.add(flat_cut("same", 3.0)), "repeated key rejected")
    expect(EyeLog.read().size() == 1, "one entry after repeated key")

    # 250 adds keep the newest 200.
    EyeLog.clear_all()
    var all_added := true
    for i in range(250):
        all_added = EyeLog.add(flat_cut("c%d" % i, 0.0)) and all_added
    var kept: Array = EyeLog.read()
    expect(all_added, "250 distinct adds all accepted")
    expect(kept.size() == 200, "keeps 200 cuts")
    expect(kept[0]["k"] == "c50" and kept[kept.size() - 1]["k"] == "c249", "keeps the newest cuts in order")

    # Damaged files never crash and give only valid entries.
    var damaged: Array = [
        "",
        "{",
        '{"version":1,"cuts":"x"}',
        '{"cuts":[1,2,3]}',
        '{"cuts":[{"k":"a","e":"NaN","a":"flat","s":1},{"k":"b","e":1e400,"a":"flat","s":0}]}',
        '{"cuts":[{"k":"ok","e":3,"a":"flat","s":1,"x":2},{"k":5,"e":1,"a":"flat","s":1},{"k":"big","e":1,"a":"flat","s":1e300},{"k":"axis","e":1,"a":"up","s":1}]}',
    ]
    for text in damaged:
        write_raw(text)
        var cuts: Array = EyeLog.read()
        var all_valid := true
        for cut in cuts:
            all_valid = all_valid and valid_cut(cut)
        expect(all_valid, "damaged file gives only valid entries: %s" % text.left(30))
    write_raw(damaged[5])
    expect(EyeLog.read().size() == 1 and EyeLog.read()[0]["k"] == "ok", "only the valid entry survives")

    # Caller's array is not mutated, and returned arrays do not change later.
    EyeLog.clear_all()
    for i in range(45):
        EyeLog.add(flat_cut("m%d" % i, 1.0))
    var cuts: Array = EyeLog.read()
    var copy: Array = cuts.duplicate()
    EyeLog.recent(cuts, 5)
    EyeLog.average_error(cuts)
    EyeLog.best_error(cuts)
    EyeLog.lean(cuts, "flat")
    EyeLog.progress(cuts)
    expect(cuts == copy, "caller array not mutated by helpers")
    EyeLog.add(flat_cut("after", 1.0))
    expect(cuts.size() == 45, "earlier read array unchanged by add")

    expect(EyeLog.average_error([]) == -1.0 and EyeLog.best_error([]) == -1.0, "empty errors are -1")
    expect(EyeLog.progress(cuts.slice(0, 39)).is_empty(), "no progress below 40 cuts")
    expect(EyeLog.progress(cuts).size() == 2, "progress with 40 or more cuts")
    expect(EyeLog.recent(cuts, 20).size() == 20, "recent takes the window")

    EyeLog.clear_all()
    expect(not FileAccess.file_exists(EyeLog.PATH) and not FileAccess.file_exists(EyeLog.PATH + ".tmp"),
        "both files removed")

    print("eye log: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
