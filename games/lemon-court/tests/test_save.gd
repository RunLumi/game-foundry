extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown names and keys are dropped; an unfinished turn that does not fit its round is dropped; a backup
## restores the same game and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Round = preload("res://scripts/round.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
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
	test_unfinished_turns()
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
	var r = Round.deal(5, 3, 1, 30)
	while not r.opened[0] or r.turn != 0:
		QaStage.step(r)
	d["round"] = r.to_dict()
	d["seats"] = ["hen", "cat"]
	var work: Array = r.table.duplicate(true)
	work.append([r.hands[0][0], r.hands[0][1]])
	d["work"] = work
	d["who"] = ["goat"]
	d["first"] = 0
	d["look_twice"] = false
	d["by_number"] = true
	d["played"] = 12
	d["won"] = 5
	d["points"] = -31
	d["dealt"] = 14
	d["seen"] = true
	d["fresh"] = [r.table[0][1]]
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d == {"round": {}, "seats": [], "work": [], "who": ["hen"], "first": 30, "look_twice": true, "by_number": false, "played": 0,
		"won": 0, "points": 0, "dealt": 0, "seen": false, "fresh": [], "reduced_motion": false, "look": "auto", "lang": ""}, "the defaults: the hen, 30 for the first play, the warning on")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d, "a missing or empty save is the defaults")
	expect(Save.clean(_valid()) == _valid(), "a good save is kept as it is")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", [[]], -1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	for v in junk:
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		expect(Save.clean(raw) == Save.defaults(), "junk in every field is the defaults: %s" % str(v))
		for field in ["round", "seats", "work"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect((out["round"] as Dictionary).is_empty() == (field != "work") and (out["work"] as Array).is_empty(), "junk as %s does not reach the table: %s" % [field, str(v)])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	expect(Save.clean({"who": ["dog", "cat", "cat", "hen"]})["who"] == ["hen", "cat"], "unknown players are dropped, each sits once")
	expect(Save.clean({"played": 3, "won": 9})["won"] == 3, "nobody wins more rounds than were played")


func test_unfinished_turns() -> void:
	var good := _valid()
	var all_gone := good.duplicate(true)
	all_gone["work"].pop_front()
	expect(Save.clean(all_gone)["work"].is_empty(), "an unfinished turn without a tile of the table is dropped")
	var twice := good.duplicate(true)
	twice["work"].append([twice["work"][0][0]])
	expect(Save.clean(twice)["work"].is_empty(), "one with a tile twice too")
	var other := good.duplicate(true)
	other["work"].append([other["round"]["hands"][1][0]])
	expect(Save.clean(other)["work"].is_empty(), "and one with somebody else's tile")
	for bad in [all_gone, twice, other]:
		expect(not Save.clean(bad)["round"].is_empty(), "the round itself is kept")


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Lemon Court"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["points"] == -31 and not back["round"].is_empty() and back["work"].size() == d["work"].size(), "the points, the round and the unfinished turn come back")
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
	var newer := JSON.stringify({"game": "Lemon Court", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Lemon Court", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Lemon Court\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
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
