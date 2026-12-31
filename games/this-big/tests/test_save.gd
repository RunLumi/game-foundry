extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown names and keys are dropped; a claim set ready that breaks a rule is dropped; a backup
## restores the same game and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Round = preload("res://scripts/round.gd")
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
	test_claim_set_ready()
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
	var r = Round.start(5, 3, 1, true, true)
	r.say(2, 3)
	r.say(3, 3)
	d["round"] = r.to_dict()
	d["seats"] = ["maud", "rita"]
	d["pick"] = [3, 5]
	d["who"] = ["olaf"]
	for k in ["wild", "spot", "likely"]:
		d[k] = false
	d["played"] = 12
	d["won"] = 5
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	d["log"] = {"mine": [1, 2, 3, 4, 5, 6], "theirs": [6, 5, 4, 3, 2, 1], "big": {"you": [4, 1], "maud": [9, 0], "olaf": [0, 0], "rita": [8, 5]}, "doubts": [7, 3], "exact": [2, 1]}
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["who"] == ["maud", "rita"] and d["wild"] and d["spot"] and d["likely"] and d["played"] == 0 and d["round"].is_empty(), "the defaults: Maud and Rita, wild ones, Exactly, the tinted board")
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
		for field in ["round", "seats", "pick", "log"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect((out["round"] as Dictionary).is_empty() == (field in ["round", "seats"]), "junk as %s does not reach the table: %s" % [field, str(v)])
			expect(field != "log" or out["log"] == Save.defaults()["log"], "junk as a log book is an empty one: %s" % str(v))
		raw = _valid()
		raw["log"]["big"] = v
		raw["log"]["mine"] = v
		expect(Save.clean(raw)["log"]["big"] == Save.defaults()["log"]["big"] and Save.clean(raw)["log"]["doubts"] == [7, 3], "junk inside the log book costs only that page: %s" % str(v))


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	expect(Save.clean({"who": ["dog", "rita", "rita", "maud"]})["who"] == ["maud", "rita"], "unknown players are dropped, each sits once")
	expect(Save.clean({"played": 3, "won": 9})["won"] == 3, "nobody wins more games than were played")
	expect(Save.clean({"log": {"doubts": [3, 9]}})["log"]["doubts"] == [3, 3], "nor more calls than were made")


func test_claim_set_ready() -> void:
	for bad in [[3, 3], [2, 6], [16, 6], [3, 7], [3, 1], [3], [3, 4, 5]]:
		var raw := _valid()
		raw["pick"] = bad
		var out := Save.clean(raw)
		expect(out["pick"] == Save.defaults()["pick"] and not out["round"].is_empty(), "a claim that may not be made is dropped, the game is kept: %s" % str(bad))


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("This Big"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["won"] == 5 and not back["round"].is_empty() and back["pick"] == [3, 5] and back["log"]["big"]["rita"] == [8, 5], "the results, the game, the choice and the log book come back")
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
	var newer := JSON.stringify({"game": "This Big", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "This Big", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"This Big\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"played\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
