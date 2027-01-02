extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown names and keys are dropped; a hand that breaks a rule is dropped; a backup
## restores the same game and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Deal = preload("res://scripts/deal.gd")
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
	var g = Deal.deal(44, "manila", true)
	for _k in 9:
		if g.options().is_empty() or not g.play(g.options()[0]):
			g.pass_by()
	var d := Save.defaults()
	d.merge({"hand": g.to_dict(), "target": 60, "next_target": 15, "totals": [5, 13, 21, 41], "level": "sharp", "rules": "manila", "locks": true, "four_colors": true, "played": 9, "won": 5,
		"reduced_motion": true, "look": "night", "lang": "de", "dealt": [40, 39, 121, 41, 119, 1, 4], "first": [17, 55]}, true)
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["target"] == 30 and d["level"] == "steady" and d["rules"] == "hk" and not d["locks"] and not d["four_colors"] and d["played"] == 0 and d["hand"].is_empty(), "the defaults")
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
		raw = _valid()
		raw["hand"] = v
		var out := Save.clean(raw)
		expect(out["hand"].is_empty() and out["totals"] == [0, 0, 0, 0] and out["played"] == 9, "junk as a hand costs the match, not the record: %s" % str(v))
		raw = _valid()
		raw["first"] = v
		raw["dealt"] = v
		out = Save.clean(raw)
		expect(out["first"] == [0, 0] and out["dealt"] == [0, 0, 0, 0, 0, 0, 0] and not out["hand"].is_empty(), "junk as a record is an empty one: %s" % str(v))


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	expect(Save.clean({"played": 3, "won": 9})["won"] == 3, "nobody wins more matches than were played")
	raw = _valid()
	raw["totals"] = [5, 5, 5, 60]
	expect(Save.clean(raw)["hand"].is_empty(), "a match that is over cannot go on")
	raw = _valid()
	raw["counted"] = true
	expect(not Save.clean(raw)["counted"], "a hand that is being played has not been counted")
	raw["hand"]["chair"] = 2
	expect(Save.clean(raw)["hand"].is_empty() or Save.clean(raw)["counted"], "a replay belongs to a hand that was counted")
	raw["counted"] = false
	expect(Save.clean(raw)["hand"].is_empty(), "and to no other")


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Rooftop Two"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["won"] == 5 and not back["hand"].is_empty() and back["totals"] == [5, 13, 21, 41] and back["first"] == [17, 55], "the results, the hand, the points and the record come back")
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
	var newer := JSON.stringify({"game": "Rooftop Two", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Rooftop Two", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Rooftop Two\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"played\": 4")  # cut off half way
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
