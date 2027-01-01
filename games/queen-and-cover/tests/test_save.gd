extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown names and keys are dropped; a board that could not have been played is dropped; a backup
## restores the same game and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Table = preload("res://scripts/table.gd")
const Brain = preload("res://scripts/brain.gd")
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
	test_round_trip()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_corrupt_file_is_fresh_start()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _valid() -> Dictionary:
	var t = Table.new()
	t.start(1)
	var was: Array = []
	for k in 9:
		var b := Brain.new()
		b.begin(t, Brain.WHO["homi"], k)
		while not b.is_done():
			b.step()
		var s := b.stroke()
		if k > 5:
			was.append({"board": t.to_dict(), "x": Save.exact(s[0]), "angle": Save.exact(s[1]), "power": Save.exact(s[2])})
		t.strike(s[0], s[1], s[2])
		t.sim.finish()
		t.settle()
	var d := Save.defaults()
	d.merge({"board": t.to_dict(), "shot": [22.5, -0.125, 0.75], "back": was, "who": "tara", "next_who": "two", "target": 25, "next_target": 12, "points": [7, 21], "laid": 4, "power": 0.375,
		"guide": "short", "record": {"nilu": [3, 4], "homi": [0, 2], "tara": [1, 9]}, "best": 23, "boards": 41, "reduced_motion": true, "look": "night", "lang": "de"}, true)
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["who"] == "nilu" and d["target"] == 1 and d["guide"] == "long" and d["boards"] == 0 and d["board"].is_empty() and d["back"].is_empty(), "the defaults")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d, "a missing or empty save is the defaults")
	expect(Save.clean(_valid()) == _valid(), "a good save is kept as it is")
	expect(Save.clean(JSON.parse_string(JSON.stringify(_valid(), "", true, true))) == _valid(), "also after the way through a file")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", [[]], -1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	for v in junk:
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		var plain := Save.defaults()
		if v is float and v >= 0.0 and v <= 1.0:
			plain["power"] = Save.exact(v)  # a strength like any other
		expect(Save.clean(raw) == plain, "junk in every field is the defaults: %s" % str(v))
		raw = _valid()
		raw["board"] = v
		var out := Save.clean(raw)
		expect(out["board"].is_empty() and out["points"] == [0, 0] and out["back"].is_empty() and out["boards"] == 41, "junk as a board costs the match, not the record: %s" % str(v))
		raw = _valid()
		raw["shot"] = v
		raw["back"] = [v]
		raw["record"] = {"nilu": v, "homi": [v, v], "tara": [1, 9]}
		out = Save.clean(raw)
		expect(out["shot"].is_empty() and out["back"].is_empty() and out["record"]["nilu"] == [0, 0] and out["record"]["tara"] == [1, 9] and not out["board"].is_empty(), "junk as a stroke is none: %s" % str(v))


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	raw["record"]["homi"] = [9, 2]
	expect(Save.clean(raw)["record"]["homi"] == [2, 2], "nobody wins more matches than were played")
	raw = _valid()
	raw["points"] = [25, 3]
	expect(Save.clean(raw)["board"].is_empty(), "a match that is over cannot go on")
	raw = _valid()
	raw["counted"] = true
	expect(not Save.clean(raw)["counted"], "a board that is being played has not been counted")
	raw = _valid()
	raw["who"] = "alone"
	expect(Save.clean(raw)["board"].is_empty(), "a board for two is not one for somebody alone")
	raw = _valid()
	raw["back"][0]["tracks"] = [[1, PackedVector2Array([Vector2.ZERO])]]
	expect(not Save.plain(raw)["back"][0].has("tracks") and raw["back"][0].has("tracks"), "the lines in the powder are not written")


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Queen & Cover"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["boards"] == 41 and not back["board"].is_empty() and back["points"] == [7, 21] and back["record"]["tara"] == [1, 9], "the board, the points and the record come back")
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
	var newer := JSON.stringify({"game": "Queen & Cover", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Queen & Cover", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Queen & Cover\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"boards\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	expect(FileAccess.file_exists(Save.PATH + ".damaged"), "and is kept aside")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
