extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys and houses are dropped; a house's state is kept only when it can be one (pressed windows that the
## front has, a count of presses that fits them); a backup restores the same houses and its display settings; other
## backups are refused; a damaged file is a fresh start and is copied aside. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var hostile := 0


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
	test_boards()
	test_round_trip()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_damaged_file_is_fresh_start()
	Save.write(Save.defaults())
	for extra in [Save.PATH + ".damaged"]:
		if FileAccess.file_exists(extra):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(extra))
	Display.clear_saved()
	expect(hostile >= 25, "at least 25 hostile cases were tried (%d)" % hostile)
	print("checks=%d failures=%d hostile=%d" % [checks, failures, hostile])
	quit(1 if failures > 0 else 0)


func _valid() -> Dictionary:
	var d := Save.defaults()
	d["house"] = 40
	d["boards"] = {"40": [5, 4], "7": [3, 2]}
	d["done"] = {"7": 2, "8": 1, "9": 3}
	d["helped"] = {"40": true}
	d["finished"] = 5
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["house"] == 0 and d["boards"].is_empty() and d["done"].is_empty() and d["helped"].is_empty() and d["finished"] == 0, "the defaults: the first house, nothing done")
	expect(d["look"] == "auto" and d["lang"] == "" and d["reduced_motion"] == false, "the defaults: the device's look and language, motion on")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d and Save.clean("x") == d and Save.clean(7) == d, "a missing or empty save is the defaults")
	expect(Save.clean(_valid()) == _valid(), "a good save is kept as it is")
	expect(Save.clean(JSON.parse_string(JSON.stringify(_valid()))) == _valid(), "also after the way through a file")
	expect(Save.HELPED < Save.ALONE and Save.ALONE < Save.FEWEST, "the better way of finishing is the larger number")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", [[]], -1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	for v in junk:
		hostile += 1
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		expect(Save.clean(raw) == Save.defaults(), "junk in every field is the defaults: %s" % str(v))
		for field in ["boards", "done", "helped"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect(out[field].is_empty() and out["house"] == 40 and out["look"] == "dusk" and out["lang"] == "de", "junk as %s costs only that: %s" % [field, str(v)])
			raw = _valid()
			raw[field]["40"] = v
			raw[field]["7"] = _valid()[field].get("7", true)
			out = Save.clean(raw)
			expect(not out[field].has("40") and out[field].has("7"), "junk for one house leaves the others: %s %s" % [field, str(v)])
		for field in ["house", "finished", "reduced_motion", "look", "lang"]:
			raw = _valid()
			raw[field] = v
			var out2 := Save.clean(raw)
			var want := _valid()
			want[field] = Save.defaults()[field] if field != "finished" else 3  # three houses are done
			expect(out2 == want, "junk as %s costs only that: %s" % [field, str(v)])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	raw["boards"]["evil"] = [1, 1]
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	for key in ["180", "-1", "x", "007", "1.5", "", " 1", "1e2", "+3", "0x10", "9999999999999999999", "3 "]:
		hostile += 1
		expect(Save.clean({"done": {key: 2}})["done"].is_empty(), "there is no house \"%s\" to be done" % key)
		expect(Save.clean({"boards": {key: [1, 1]}})["boards"].is_empty(), "there is no house \"%s\" to be left half done" % key)
		expect(Save.clean({"helped": {key: true}})["helped"].is_empty(), "there is no house \"%s\" to be helped in" % key)
	expect(Save.clean({"done": {3: 2, 4.0: 2}})["done"].is_empty(), "a house is named by text, not by a number")
	expect(Save.clean({"done": {"0": 1, "179": 3}})["done"] == {"0": 1, "179": 3}, "the first house and the last are houses")
	expect(Save.clean({"done": {"3": 3, "4": 0, "5": 1, "6": 4, "7": -1, "8": 2.5, "9": "2", "10": true, "11": 2.0}})["done"] == {"3": 3, "5": 1, "11": 2}, "done with help, alone or in the fewest presses, nothing else")
	expect(typeof(Save.clean({"done": {"11": 2.0}})["done"]["11"]) == TYPE_INT, "a number from a file becomes a whole number")
	expect(Save.clean({"helped": {"3": true, "4": false, "5": 1, "6": "true"}})["helped"] == {"3": true}, "helped is yes or nothing")
	expect(Save.clean({"finished": 0, "done": {"1": 1, "2": 2}})["finished"] == 2, "at least as many finished as are done")
	expect(Save.clean({"finished": 40, "done": {"1": 1}})["finished"] == 40, "a house done twice counts twice")
	for pair in [[179, 179], [180, 0], [-1, 0], [3.0, 3], [1e9, 0], ["5", 0]]:
		expect(Save.clean({"house": pair[0]})["house"] == pair[1], "house %s opens house %d" % [str(pair[0]), pair[1]])
	for look in ["auto", "day", "dusk"]:
		expect(Save.clean({"look": look})["look"] == look, "the look %s is kept" % look)
	for lang in ["en", "de", "zh_Hant", "pt_BR"]:
		expect(Save.clean({"lang": lang})["lang"] == lang, "the language %s is kept" % lang)
	for lang in ["vi", "xx", "EN", "de_DE", "zh"]:
		hostile += 1
		expect(Save.clean({"lang": lang})["lang"] == "", "the language %s is not one of ours" % lang)


## What a house may have been left as: pressed windows as bits, and how many presses were made.
func test_boards() -> void:
	var n := int(Houses.all()[40]["front"]["n"])
	var all_windows := (1 << n) - 1
	for good in [[1, 1], [1, 3], [0, 2], [5, 2], [5, 4], [all_windows, n], [all_windows, n + 2], [1 << (n - 1), 1], [1, Save.MOST_PRESSES], [1.0, 3.0]]:
		var kept: Array = Save.clean({"boards": {"40": good}})["boards"].get("40", [])
		expect(kept == [int(good[0]), int(good[1])], "a house left with windows %s after %s presses is kept" % [str(good[0]), str(good[1])])
		expect(kept.size() == 2 and typeof(kept[0]) == TYPE_INT and typeof(kept[1]) == TYPE_INT, "as whole numbers")
		expect(Save.board(good, 40) == kept, "board() says the same")
	var bad: Array = [
		[1 << n, 1], [(1 << n) | 1, 2], [all_windows + 1, 1], [1 << 40, 1], [1 << 62, 1], [-1, 1], [-5, 3],  # windows the front does not have
		[1, 2], [3, 3], [0, 1], [5, 3], [all_windows, n + 1],  # an odd count for an even number of windows, and the other way round
		[7, 1], [3, 0], [all_windows, n - 2], [1, 0],  # fewer presses than pressed windows
		[0, 0],  # nothing pressed is not saved
		[1, Save.MOST_PRESSES + 2], [1, 1e30], [1e30, 1], [1, INF], [1, -1], [1, -3],  # too many, or fewer than none
		[NAN, 1], [1, NAN], [1.5, 2], [1, 1.5], ["1", 1], [1, "1"], [null, null], [true, true], [[1], [1]],  # not whole numbers
		[1], [1, 1, 1], [], {"0": 1, "1": 1}, "1,1", 11, null, true,  # not a pair
	]
	for v in bad:
		hostile += 1
		expect(Save.clean({"boards": {"40": v}})["boards"].is_empty(), "no house is left as %s" % str(v))
		expect(Save.board(v, 40).is_empty(), "board() refuses %s" % str(v))
	# The same pair can fit one front and not another: the first house has nine windows.
	expect(Save.clean({"boards": {"0": [1 << 9, 1]}})["boards"].is_empty() and Save.clean({"boards": {"179": [1 << 9, 1]}})["boards"].size() == 1, "the windows are checked against the house they belong to")
	# Whatever is kept, the lights follow from it and the count fits.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var kept_count := 0
	for _k in 2000:
		var i := rng.randi_range(0, Houses.count() - 1)
		var pair := [rng.randi_range(-2, 1 << 12), rng.randi_range(-2, 14)]
		var out: Dictionary = Save.clean({"boards": {str(i): pair}})["boards"]
		if out.is_empty():
			continue
		kept_count += 1
		var pressed: int = out[str(i)][0]
		var presses: int = out[str(i)][1]
		expect(pressed >= 0 and pressed < 1 << int(Houses.all()[i]["front"]["n"]) and presses >= maxi(1, Lights.count(pressed)) and (presses - Lights.count(pressed)) % 2 == 0, "a kept state can be reached by pressing: %s in house %d" % [str(pair), i])
	expect(kept_count > 50, "some random states were kept (%d)" % kept_count)


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")
	expect(JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))["version"] == Save.VERSION, "the file names its version")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Goodnight Row"), "a backup names its game in plain text")
	expect(text.contains("\n"), "and is laid out for a person to read")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["finished"] == 5 and back["boards"] == {"40": [5, 4], "7": [3, 2]} and back["done"]["8"] == 1 and back["helped"] == {"40": true}, "what is done and every pressed window come back")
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
	Save.apply_display("[1, 2]")
	Save.apply_display(JSON.stringify({"display": {"sound": "no", "larger_text": 1}}))
	expect(Feedback.sound_on and not Display.large_text, "a backup without readable display settings changes nothing")
	# A backup with a hostile state is cleaned like a save.
	var dirty := JSON.stringify({"game": Save.NAME, "version": Save.VERSION, "state": {"house": 999, "boards": {"40": [1, 2], "7": [3, 2]}, "done": {"200": 3}, "look": "neon"}})
	var cleaned := Save.restore(dirty)
	hostile += 1
	expect(cleaned["house"] == 0 and cleaned["boards"] == {"7": [3, 2]} and cleaned["done"].is_empty() and cleaned["look"] == "auto", "a backup is checked on the way in like a save")


func test_restore_refuses_others() -> void:
	var state := Save.clean(_valid())
	var other := JSON.stringify({"game": "Wake the Cat", "version": 1, "state": state})
	expect(Save.restore(other).is_empty(), "a backup of another game is refused")
	var near := JSON.stringify({"game": "goodnight row", "version": 1, "state": state})
	expect(Save.restore(near).is_empty(), "the name must be ours to the letter")
	var newer := JSON.stringify({"game": "Goodnight Row", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var text_version := JSON.stringify({"game": "Goodnight Row", "version": "1", "state": state})
	expect(Save.restore(text_version).is_empty(), "a version that is not a number is refused")
	var no_state := JSON.stringify({"game": "Goodnight Row", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	var list_game := JSON.stringify({"game": ["Goodnight Row"], "version": 1, "state": state})
	expect(Save.restore(list_game).is_empty(), "a game name that is not text is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("").is_empty(), "empty text is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Goodnight Row\", \"version\": 1, \"state\": {}, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")
	var just_under := "{\"game\": \"Goodnight Row\", \"version\": 1, \"state\": {\"house\": 12}, \"pad\": \"" + "x".repeat(Save.MAX_BYTES - 200) + "\"}"
	expect(just_under.length() <= Save.MAX_BYTES and Save.restore(just_under).get("house") == 12, "one under the limit is read")
	expect(not Save.restore(JSON.stringify({"game": "Goodnight Row", "version": 1, "state": state})).is_empty(), "and ours is taken")
	hostile += 10


func test_damaged_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"finished\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a damaged file on disk loads as a fresh start")
	expect(FileAccess.get_file_as_string(Save.PATH + ".damaged").contains("\"finished\": 4"), "and is copied aside before the next save writes over it")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	expect(FileAccess.get_file_as_string(Save.PATH + ".damaged").contains("\"version\":9"), "and is copied aside too")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("[1, 2, 3]")
	f.close()
	expect(Save.read() == Save.defaults(), "a file that is a list loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": "gone"}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file without a state loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\", \"state\": {\"house\": 5}}")
	f.close()
	expect(Save.read() == Save.defaults(), "a file over the size limit is not read")
	hostile += 5
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
