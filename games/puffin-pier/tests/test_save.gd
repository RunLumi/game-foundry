extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys are dropped; a backup restores the same game and its display settings; a backup of another
## game, another version or another shape is refused; a corrupt or foreign file on disk loads as a fresh start.
## Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Pier = preload("res://scripts/pier.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("save test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	test_defaults()
	test_thirty_kinds_of_junk()
	test_unknown_keys_dropped()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_corrupt_file_is_fresh_start()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _valid() -> Dictionary:
	var d := Save.defaults()
	d["table"] = 7
	d["two"] = true
	d["won"] = {"3": 2, "7": 5}
	d["finished"] = 12
	d["pace"] = "brisk"
	d["to_win"] = 7
	d["help_near"] = 2
	d["help_far"] = 1
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	d["open"] = {"one12": Save.defaults()["open"]}  # no open game: the key is dropped on the way in
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d == {"table": 0, "two": false, "won": {}, "open": {}, "finished": 0, "pace": "middle", "to_win": 5,
		"help_near": 0, "help_far": 0, "reduced_motion": false, "look": "auto", "lang": ""},
		"the defaults: table 0, one person, nothing won, middle pace, first to 5, no help, automatic look")
	expect(Save.clean(null) == d, "a missing save is the defaults")
	expect(Save.clean([]) == d, "a save that is not a dictionary is the defaults")
	expect(Save.clean({}) == d, "an empty save is the defaults")
	expect(Pier.count() == 30, "the pier has thirty tables for the save to check against")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, -1, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "BRISK", -7, 1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "tables", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	var fresh := Save.defaults()
	var kinds_ok := 0
	for v in junk:
		var raw := {"table": v, "two": v, "finished": v, "pace": v, "to_win": v, "help_near": v, "help_far": v,
			"reduced_motion": v, "look": v, "lang": v, "won": v, "open": v}
		if Save.clean(raw) == fresh:
			kinds_ok += 1
	expect(kinds_ok == junk.size(), "junk in every field falls back to the defaults (%d of %d kinds)" % [kinds_ok, junk.size()])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	raw["script"] = [1, 2]
	var out := Save.clean(raw)
	expect(not out.has("evil") and not out.has("script"), "unknown keys are dropped")
	expect(out.keys().size() == Save.defaults().keys().size(), "the cleaned save has exactly the known keys (%d)" % out.keys().size())
	expect(out["table"] == 7 and out["won"] == {"3": 2, "7": 5}, "known keys survive next to unknown ones")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Puffin Pier"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["won"] == {"3": 2, "7": 5} and back["pace"] == "brisk" and back["table"] == 7, "the lamps, pace and table come back")
	Feedback.set_sound(false)
	Display.set_large_text(true)
	var with_display := Save.backup(d)
	Feedback.set_sound(true)
	Display.set_large_text(false)
	Save.apply_display(with_display)
	expect(Feedback.sound_on == false and Display.large_text == true, "the display settings in a backup are applied")
	Feedback.set_sound(true)
	Display.set_large_text(false)
	Save.apply_display("{not json")
	expect(Feedback.sound_on and not Display.large_text, "a backup without readable display settings changes nothing")


func test_restore_refuses_others() -> void:
	var state := Save.clean(_valid())
	var other := JSON.stringify({"game": "Mind the Piano", "version": 1, "state": state})
	expect(Save.restore(other).is_empty(), "a backup of another game is refused")
	var newer := JSON.stringify({"game": "Puffin Pier", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Puffin Pier", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Puffin Pier\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"table\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
