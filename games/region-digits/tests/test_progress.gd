extends SceneTree
# Saved progress: a save round-trips, a missing file starts fresh, and a damaged save is set aside
# as a .bad copy without stopping the game. Uses its own files under user:// (the test runner gives
# every suite a fresh HOME).

const ProgressStore := preload("res://scripts/play/progress_store.gd")

const PATH := "user://test_region_digits_progress.json"

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_cleanup()
	_check(ProgressStore.load_progress(PATH) == ProgressStore.fresh(), "a missing save starts fresh")

	var data := {
		"version": ProgressStore.VERSION,
		"current": 7,
		"boards": {"5x5-01": {"values": [0, 3, 0, 1], "solved": false}, "6x6-02": {"values": [2], "solved": true}},
	}
	_check(ProgressStore.save_progress(data, PATH), "progress is written")
	var back := ProgressStore.load_progress(PATH)
	_check(int(back["current"]) == 7, "the current board is restored")
	_check(back["boards"]["5x5-01"]["values"] == [0, 3, 0, 1], "a board's digits are restored")
	_check(back["boards"]["6x6-02"]["solved"] == true, "the solved flag is restored")

	var messy := {"version": ProgressStore.VERSION, "current": -4, "boards": {"x": {"values": ["a", 2.0], "solved": "yes"}, "y": "junk"}}
	_write_raw(JSON.stringify(messy))
	var clean := ProgressStore.load_progress(PATH)
	_check(int(clean["current"]) == 0, "a negative current board becomes 0")
	_check(clean["boards"].has("x") and clean["boards"]["x"]["values"] == [0, 2], "non-numeric digits become blank")
	_check(not clean["boards"].has("y"), "a malformed board entry is dropped")

	_write_raw("{not json at all")
	_check(ProgressStore.load_progress(PATH) == ProgressStore.fresh(), "a damaged save starts fresh")
	_check(FileAccess.file_exists(PATH + ".bad"), "the damaged save is kept aside as .bad")

	_write_raw(JSON.stringify({"version": 99, "current": 3, "boards": {}}))
	_check(ProgressStore.load_progress(PATH) == ProgressStore.fresh(), "a save from another version starts fresh")

	_write_raw('{"version": null, "current": 1, "boards": {}}')
	_check(ProgressStore.load_progress(PATH) == ProgressStore.fresh(), "a save with a null version starts fresh, without a crash")

	ProgressStore.save_progress(data, PATH)
	_write_raw(JSON.stringify({"version": ProgressStore.VERSION, "current": 2, "boards": {"5x5-01": {"values": [1, 2], "solved": true}}}))
	var again := ProgressStore.load_progress(PATH)
	_check(int(again["current"]) == 2 and again["boards"]["5x5-01"]["solved"] == true, "a valid save is read back after a rewrite")

	_cleanup()
	print("SUMMARY test_progress: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures > 0 else 0)


func _write_raw(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bad"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
