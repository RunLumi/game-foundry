extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys and gardens are dropped; a position that cannot be is dropped; a backup
## restores the same gardens and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Solver = preload("res://scripts/solver.gd")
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
	test_positions()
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
	d["garden"] = 40
	d["boards"] = {"40": _after(40, 2), "7": _after(7, 99)}
	d["past"] = {"40": [_after(40, 0), _after(40, 1)], "7": [_after(7, 0)]}
	d["done"] = {"7": 2, "8": 1}
	d["helped"] = {"40": true}
	d["finished"] = 5
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


## The position of a garden after so many pushes of its solution.
func _after(i: int, pushes: int) -> Array:
	var g := Gardens.open(i)
	var end := Garden.perform(g, g["start"], g["man"], Solver.solve(g, g["start"], g["man"])["way"].slice(0, pushes))
	return Garden.pack(end["boxes"], end["man"])


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["garden"] == 0 and d["boards"].is_empty() and d["done"].is_empty() and d["finished"] == 0, "the defaults: the first garden, nothing done")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d, "a missing or empty save is the defaults")
	expect(Save.clean(_valid()) == _valid(), "a good save is kept as it is")
	expect(Save.clean(JSON.parse_string(JSON.stringify(_valid()))) == _valid(), "also after the way through a file")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", [[]], -1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	for v in junk:
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		expect(Save.clean(raw) == Save.defaults(), "junk in every field is the defaults: %s" % str(v))
		for field in ["boards", "past", "done", "helped"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect(out[field].is_empty() and out["garden"] == 40, "junk as %s costs only that: %s" % [field, str(v)])
			raw = _valid()
			raw[field]["40"] = v
			raw[field]["7"] = _valid()[field].get("7", true)
			out = Save.clean(raw)
			expect(out[field].size() <= 3 and out[field].has("7"), "junk for one garden leaves the others: %s %s" % [field, str(v)])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	for key in ["180", "-1", "x", "007", "1.5", ""]:
		expect(Save.clean({"done": {key: 2}})["done"].is_empty(), "there is no garden %s" % key)
	expect(Save.clean({"done": {"3": 3, "4": 0, "5": 1}})["done"] == {"5": 1}, "done alone, or with the hint, nothing else")
	expect(Save.clean({"finished": 0, "done": {"1": 1, "2": 2}})["finished"] == 2, "at least as many finished as are done")


func test_positions() -> void:
	var good := _after(40, 2)
	for bad in [good.slice(1), good + [1], [good[0], good[0]] + good.slice(2), [99] + good.slice(1), "x", null, 5]:
		expect(Save.clean({"boards": {"40": bad}})["boards"].is_empty(), "no position from %s" % str(bad))
	var raw := _valid()
	raw["past"] = {"40": [good, "x", [1, 2, 3, 4, 5, 6, 7], _after(40, 1)], "64": "x", "65": [[1]]}
	expect(Save.clean(raw)["past"] == {"40": [good, _after(40, 1)]}, "what is no position is left out of the way back")
	raw["past"] = {"40": []}
	for _k in Save.PAST + 50:
		raw["past"]["40"].append(good)
	expect(Save.clean(raw)["past"]["40"].size() == Save.PAST, "the way back has an end")
	var all := Save.defaults()
	for i in Gardens.count():
		all["boards"][str(i)] = _after(i, 0)
		all["past"][str(i)] = range(Save.PAST).map(func(_k: int) -> Array: return _after_start(i))
	expect(Save.backup(all).length() < Save.MAX_BYTES, "even the largest save can be read again (%d)" % Save.backup(all).length())


func _after_start(i: int) -> Array:
	return Garden.pack(Gardens.open(i)["start"], Gardens.open(i)["man"])


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Pumpkin Cellar"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["finished"] == 5 and back["boards"].size() == 2 and back["done"]["8"] == 1, "what is done and every pumpkin come back")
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
	var newer := JSON.stringify({"game": "Pumpkin Cellar", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Pumpkin Cellar", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Pumpkin Cellar\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"finished\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	expect(FileAccess.get_file_as_string(Save.PATH + ".damaged").contains("\"finished\": 4"), "and is kept beside the new one")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
