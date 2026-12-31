extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown ids and keys are dropped; set pieces are each once and on the board; a finished cut and a bad
## seed are dropped; a backup restores the same game and its display settings; a backup of another
## game, another version or another shape is refused; a corrupt or foreign file on disk loads as a fresh start.
## Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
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
	test_unfinished_pictures()
	test_round_trip()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_corrupt_file_is_fresh_start()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _valid() -> Dictionary:
	var d := Save.defaults()
	d["picture"] = "bookcat"
	d["size"] = "large"
	d["open"] = {"bookcat/large": {"seed": 77, "set": [0, 5, 53]}, "lock/small": {"seed": 0, "set": []}}
	d["done"] = {"umbrellas/small": 2, "clocks/middle": 5}
	d["finished"] = 12
	d["begun"] = true
	d["rest"] = 4711
	d["under"] = "faint"
	d["lid"] = false
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d == {"picture": "umbrellas", "size": "small", "open": {}, "done": {}, "finished": 0,
		"begun": false, "rest": -1, "under": "none", "lid": true, "reduced_motion": false, "look": "auto", "lang": ""},
		"the defaults: the first picture, small, nothing begun or done, a bare board, the lid on, automatic look")
	expect(Save.clean(null) == d, "a missing save is the defaults")
	expect(Save.clean([]) == d, "a save that is not a dictionary is the defaults")
	expect(Save.clean({}) == d, "an empty save is the defaults")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, -1, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", -7, 1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	var fresh := Save.defaults()
	var kinds_ok := 0
	for v in junk:
		var raw := {}
		for field in fresh:
			raw[field] = v
		if Save.clean(raw) == fresh:
			kinds_ok += 1
		var inside := {"done": {"umbrellas/small": v}, "open": {"umbrellas/small": v}}
		var seeded := {"open": {"umbrellas/small": {"seed": v, "set": v}}}
		var times := 1 if v is float and v == 1.0 else 0
		expect((Save.clean(inside)["done"] as Dictionary).size() == times, "junk as a count is dropped: %s" % str(v))
		expect((Save.clean(inside)["open"] as Dictionary).is_empty(), "junk as a begun picture is dropped: %s" % str(v))
		expect((Save.clean(seeded)["open"] as Dictionary).is_empty(), "junk as a seed and pieces is dropped: %s" % str(v))
	expect(kinds_ok == junk.size(), "junk in every field falls back to the defaults (%d of %d kinds)" % [kinds_ok, junk.size()])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	raw["script"] = [1, 2]
	raw["open"]["nowhere/small"] = {"seed": 1, "set": [1]}
	raw["open"]["lock/huge"] = {"seed": 1, "set": [1]}
	raw["done"]["nowhere/small"] = 3
	var out := Save.clean(raw)
	expect(not out.has("evil") and not out.has("script"), "unknown keys are dropped")
	expect(out.keys().size() == Save.defaults().keys().size(), "the cleaned save has exactly the known keys (%d)" % out.keys().size())
	expect((out["open"] as Dictionary).keys().size() == 2 and (out["done"] as Dictionary).keys().size() == 2, "unknown pictures and sizes are dropped")
	expect(out["picture"] == "bookcat" and out["done"]["clocks/middle"] == 5, "known keys survive next to unknown ones")
	var wild := Save.clean({"picture": "nowhere", "size": "huge", "finished": 1e30, "under": "all", "look": "night", "lang": "vi"})
	expect(wild == Save.defaults(), "unknown ids and a huge number are the defaults")


func _open_game(seed_value: Variant, pieces: Array) -> Dictionary:
	return Save.clean({"open": {"umbrellas/small": {"seed": seed_value, "set": pieces}}})["open"]


func test_unfinished_pictures() -> void:
	var n := Cut.count("small")
	var got := _open_game(9, [0, 1, 1, 2, -1, n, 999, 1e12, NAN, INF, "3", 2.5, null])
	expect(got.get("umbrellas/small", {}).get("set") == [0, 1, 2], "set pieces are each once and on the board: %s" % str(got))
	expect(_open_game(9, range(n)).is_empty(), "a cut with every piece set is dropped")
	expect(_open_game(9, range(n) + range(n)).is_empty(), "a cut with every piece set twice is dropped")
	for bad in [-1, -7.0, 2000000001, 1e12, NAN, INF, 2.5, "4", null]:
		expect(_open_game(bad, [1]).is_empty(), "a seed of %s drops the cut" % str(bad))
	expect(_open_game(2000000000, [1]).size() == 1 and _open_game(0, []).size() == 1, "the lowest and highest seeds are kept")


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Whimwood"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["done"] == d["done"] and back["picture"] == "bookcat" and back["open"]["bookcat/large"]["set"] == [0, 5, 53], "the stars, picture and begun cut come back")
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
	var newer := JSON.stringify({"game": "Whimwood", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Whimwood", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Whimwood\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"finished\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
