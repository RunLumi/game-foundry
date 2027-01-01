extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys and rooms are dropped; a mirror where none may stand is dropped; a backup
## restores the same rooms and its display settings; other backups are refused; a corrupt file is a fresh start.

const Save = preload("res://scripts/save.gd")
const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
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
	test_mirrors()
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
	d["room"] = 40
	d["boards"] = {"40": Save.pack({Room.squares(Rooms.all()[40], ["."])[2]: 1}), "7": Save.pack(Room.answer(Rooms.all()[7]))}
	d["done"] = {"7": 2, "8": 1}
	d["helped"] = {"40": true}
	d["finished"] = 5
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["room"] == 0 and d["boards"].is_empty() and d["done"].is_empty() and d["finished"] == 0, "the defaults: the first room, nothing done")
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
		for field in ["boards", "done", "helped"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect(out[field].is_empty() and out["room"] == 40, "junk as %s costs only that: %s" % [field, str(v)])
			raw = _valid()
			raw[field]["40"] = v
			raw[field]["7"] = _valid()[field].get("7", true)
			out = Save.clean(raw)
			expect(out[field].size() <= 3 and out[field].has("7"), "junk for one room leaves the others: %s %s" % [field, str(v)])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	for key in ["180", "-1", "x", "007", "1.5", ""]:
		expect(Save.clean({"done": {key: 2}})["done"].is_empty(), "there is no room %s" % key)
	expect(Save.clean({"done": {"3": 3, "4": 0, "5": 1}})["done"] == {"5": 1}, "done alone, or with the hint, nothing else")
	expect(Save.clean({"finished": 0, "done": {"1": 1, "2": 2}})["finished"] == 2, "at least as many finished as are done")


func test_mirrors() -> void:
	var room: Dictionary = Rooms.all()[40]
	var free := Room.squares(room, ["."])
	var many := []
	for at in free:
		many.append([at.x, at.y, 1])
	expect(Save.clean({"boards": {"40": many}})["boards"]["40"].size() == room["n"], "never more mirrors than there are")
	for what in Room.squares(room, ["#", "C", "F"]):
		expect(Save.clean({"boards": {"40": [[what.x, what.y, 1]]}})["boards"].is_empty(), "no mirror on %s" % str(what))
	for bad in [[0, 0], [0, 0, 3], [0, 0, 0], [-1, 0, 1], [9, 0, 1], [0.5, 0, 1], ["0", 0, 1], 5, null]:
		expect(Save.clean({"boards": {"40": [bad]}})["boards"].is_empty(), "no mirror from %s" % str(bad))


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Wake the Cat"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["finished"] == 5 and back["boards"].size() == 2 and back["done"]["8"] == 1, "what is done and every mirror come back")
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
	var newer := JSON.stringify({"game": "Wake the Cat", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Wake the Cat", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Wake the Cat\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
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
