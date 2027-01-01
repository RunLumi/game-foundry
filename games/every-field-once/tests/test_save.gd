extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys and maps are dropped; a road is kept only when it can be one (a line of 0 and 1 as long as the
## map has stretches, with at least one laid); a backup restores the same roads and its display settings; other
## backups are refused; a damaged, oversized or hostile file is a fresh start, is copied aside, and the real
## scene opens on it without a fault. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Parish = preload("res://scripts/parish.gd")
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
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("save test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	test_defaults()
	test_thirty_kinds_of_junk()
	test_unknown_keys_dropped()
	test_roads()
	test_round_trip()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_damaged_file_is_fresh_start()
	await test_scene_on_hostile_files()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _junk() -> Array:
	return [null, true, false, 0, -1, 1, 3, 7.5, -0.0, 1e30, -1e30, NAN, INF, "", "x", "0", "1", "auto ", "DAY", "01x", [], [1], [[]], {}, {"a": 1},
		"\u0000", "😀", 99999999999, "-1", ["0", "1"]]


func _valid() -> Dictionary:
	var d := Save.defaults()
	d["map"] = 42
	d["roads"] = {"42": QaStage.whole(42), "3": QaStage.whole(3), "179": QaStage.whole(179)}
	d["done"] = {"3": Save.ALONE, "179": Save.HELPED}  # both have their finished road above
	d["helped"] = {"42": true}
	d["finished"] = 5
	d["reduced_motion"] = true
	d["look"] = "night"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["map"] == 0 and d["roads"].is_empty() and d["done"].is_empty() and d["helped"].is_empty(), "a new player starts on the first map with nothing laid")
	expect(d["finished"] == 0 and d["reduced_motion"] == false and d["look"] == "auto" and d["lang"] == "", "and with the device's look and language")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean("x") == d and Save.clean({}) == d, "anything that is not saved data is the defaults")
	expect(Save.clean(_valid()) == _valid(), "valid data passes unchanged")
	expect(_junk().size() == 30, "thirty kinds of junk")


func test_thirty_kinds_of_junk() -> void:
	var fresh := Save.defaults()
	for key in fresh.keys():
		for junk in _junk():
			var d := _valid()
			d[key] = junk
			var out := Save.clean(d)
			expect(out.keys() == fresh.keys(), "%s = %s: the same fields come out" % [key, str(junk)])
			expect(typeof(out[key]) == typeof(fresh[key]), "%s = %s: the field keeps its kind" % [key, str(junk)])
			expect(out["map"] is int and out["map"] >= 0 and out["map"] < Parish.count(), "%s = %s: the map is one of the 180" % [key, str(junk)])
			expect(out["look"] in ["auto", "day", "night"], "%s = %s: the look is one of the three" % [key, str(junk)])
			for i in out["roads"]:
				expect(not Save.road(out["roads"][i], int(i)).is_empty(), "%s = %s: every kept road can be one" % [key, str(junk)])
			for key_done in out["done"]:
				expect(out["roads"].has(key_done) and Parish.board(int(key_done)).is_done(Save.road(out["roads"][key_done], int(key_done))), "%s = %s: a map counts as finished only with its finished road" % [key, str(junk)])
			for other in fresh.keys():
				# without its road a map is not finished, so junk roads take the finishes with them
				if other != key and other != "finished" and not (key == "roads" and other == "done"):
					expect(out[other] == _valid()[other], "%s = %s: %s is untouched" % [key, str(junk), other])
	# junk inside the tables
	for junk in _junk():
		var d := _valid()
		d["roads"]["5"] = junk
		d["done"]["5"] = junk
		d["helped"]["5"] = junk
		var out := Save.clean(d)
		expect(not out["roads"].has("5"), "a road of %s is dropped" % str(junk))
		expect(not out["done"].has("5") or (out["done"]["5"] in [Save.HELPED, Save.ALONE] and junk is int), "a finish of %s is dropped" % str(junk))
		expect(not out["helped"].has("5") or junk is bool, "a help mark of %s is dropped" % str(junk))
		expect(out["roads"].size() == 3 and out["done"].has("3"), "and the rest stays")


func test_unknown_keys_dropped() -> void:
	var d := _valid()
	d["coins"] = 999
	d["roads"]["180"] = QaStage.whole(0)
	d["roads"]["-1"] = QaStage.whole(0)
	d["roads"]["03"] = QaStage.whole(3)
	d["roads"]["x"] = "1"
	d["roads"][7] = QaStage.whole(7)
	d["done"]["9999"] = Save.ALONE
	d["done"]["1.0"] = Save.ALONE
	d["helped"]["abc"] = true
	var out := Save.clean(d)
	expect(not out.has("coins"), "an unknown field is dropped")
	expect(out["roads"].keys().size() == 3 and out["done"].keys().size() == 2 and out["helped"].keys() == ["42"], "maps that do not exist are dropped: %s" % str(out["roads"].keys()))
	d["done"] = {}
	for i in 12:
		d["done"][str(i)] = Save.ALONE
		d["roads"][str(i)] = QaStage.whole(i)
	d["finished"] = 2
	expect(Save.clean(d)["finished"] == 12 and Save.clean(d)["done"].size() == 12, "finished is never less than the finished maps")
	# a map counts as finished only while its stored road is a finished road
	var hand := Save.defaults()
	for i in 30:
		hand["done"][str(i)] = Save.ALONE
	expect(Save.clean(hand)["done"].is_empty(), "a save made by hand with finishes and no roads shows nothing finished")
	hand["roads"] = {"4": QaStage.whole(4), "5": "1" + QaStage.whole(5).substr(1), "6": QaStage.whole(6).left(3) + "0".repeat(Parish.board(6).ne - 3)}
	var kept_done: Dictionary = Save.clean(hand)["done"]
	expect(kept_done.keys() == ["4"] or (kept_done.size() <= 2 and kept_done.has("4") and not kept_done.has("6")), "only the map whose road is finished counts: %s" % str(kept_done.keys()))
	for key in kept_done:
		expect(Parish.board(int(key)).is_done(Save.road(hand["roads"][key], int(key))), "map %s: its road is a finished road" % key)


func test_roads() -> void:
	for i in [0, 30, 60, 90, 120, 150, 179]:
		var b = Parish.board(i)
		var whole := QaStage.whole(i)
		expect(whole.length() == b.ne and Save.road(whole, i).size() == b.ne, "map %d: its whole road is kept" % i)
		expect(b.is_done(Save.road(whole, i)), "map %d: and is the finished road" % i)
		expect(Save.line(Save.road(whole, i)) == whole, "map %d: a road is saved as it was read" % i)
		expect(Save.road("0".repeat(b.ne), i).is_empty(), "map %d: a road with no stretch is not kept" % i)
		expect(Save.road("1".repeat(b.ne), i).size() == b.ne, "map %d: every stretch laid is a road, if a poor one" % i)
		expect(Save.road(whole + "1", i).is_empty() and Save.road(whole.left(b.ne - 1), i).is_empty(), "map %d: a line too long or too short is refused" % i)
		expect(Save.road("2" + whole.substr(1), i).is_empty() and Save.road(" " + whole.substr(1), i).is_empty() and Save.road("١" + whole.substr(1), i).is_empty(), "map %d: other marks are refused" % i)
		expect(Save.road(Array(whole.split("")), i).is_empty() and Save.road(12, i).is_empty() and Save.road(null, i).is_empty(), "map %d: what is not a line is refused" % i)
	expect(Save.road(QaStage.whole(0), 179).is_empty(), "the road of one map is not the road of another")
	var one: Array = Save.road("1" + "0".repeat(Parish.board(0).ne - 1), 0)
	expect(one.count(true) == 1 and one[0] == true, "a single stretch is kept where it was")


func test_round_trip() -> void:
	expect(Save.write(_valid()), "the data is written")
	expect(Save.read() == _valid(), "and read back the same")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "written in one step: no half file is left")
	expect(Save.write(Save.defaults()) and Save.read() == Save.defaults(), "and the defaults too")


func test_backup_round_trip() -> void:
	Feedback.set_sound(false)
	Feedback.set_haptics(true)
	Display.set_large_text(true)
	Display.set_high_contrast(false)
	var text := Save.backup(_valid())
	expect(text.contains("\"Every Field Once\"") and text.contains("\n"), "a backup is text a person can read")
	expect(Save.restore(text) == _valid(), "it restores the same roads and settings")
	Feedback.set_sound(true)
	Feedback.set_haptics(false)
	Display.set_large_text(false)
	Display.set_high_contrast(true)
	Save.apply_display(text)
	expect(not Feedback.sound_on and Feedback.haptics_on and Display.large_text and not Display.high_contrast, "and the sound and display settings it was made with")
	Save.apply_display("not json")
	Save.apply_display("{\"display\": {\"sound\": 3, \"larger_text\": \"yes\"}}")
	expect(not Feedback.sound_on and Display.large_text, "junk settings change nothing")
	Feedback.set_sound(true)
	Feedback.set_haptics(true)
	Display.set_large_text(false)
	Display.set_high_contrast(false)


func test_restore_refuses_others() -> void:
	var good: Dictionary = JSON.parse_string(Save.backup(_valid()))
	for junk in ["", "hello", "[]", "{}", "null", "{\"game\": \"Every Field Once\"}", "{" + "x".repeat(50)]:
		expect(Save.restore(junk).is_empty(), "refused: %s" % junk.left(30))
	var other := good.duplicate(true)
	other["game"] = "Goodnight Row"
	expect(Save.restore(JSON.stringify(other)).is_empty(), "another game's backup is refused")
	other = good.duplicate(true)
	other["game"] = 7
	expect(Save.restore(JSON.stringify(other)).is_empty(), "a backup with no name is refused")
	for v in [2, 0, "1", null, 1.5]:
		other = good.duplicate(true)
		other["version"] = v
		expect(Save.restore(JSON.stringify(other)).is_empty(), "version %s is refused" % str(v))
	other = good.duplicate(true)
	other["state"] = [1, 2]
	expect(Save.restore(JSON.stringify(other)).is_empty(), "a backup without a state is refused")
	expect(Save.restore(" ".repeat(Save.MAX_BYTES + 1)).is_empty(), "a text that is too long is refused unread")
	other = good.duplicate(true)
	other["state"]["roads"]["42"] = "junk"
	other["state"]["map"] = 5000
	var kept := Save.restore(JSON.stringify(other))
	expect(not kept.is_empty() and not kept["roads"].has("42") and kept["map"] == 0 and kept["roads"].has("3"), "a backup with bad parts restores the good ones")


func _put(text: String) -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_damaged_file_is_fresh_start() -> void:
	var aside := Save.PATH + ".damaged"
	for text in ["", "{", "not json at all", "[1, 2, 3]", "{\"version\": 2, \"state\": {}}", "{\"version\": \"1\", \"state\": {}}", "{\"state\": {\"map\": 4}}"]:
		if FileAccess.file_exists(aside):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(aside))
		_put(text)
		expect(Save.read() == Save.defaults(), "a damaged file is a fresh start: %s" % text.left(24))
		expect(FileAccess.file_exists(aside) and FileAccess.get_file_as_string(aside) == text, "and is copied aside: %s" % text.left(24))
	_put("{\"version\": 1, \"state\": \"x\"}")
	expect(Save.read() == Save.defaults(), "a file with no state is a fresh start")
	_put("{\"version\": 1, \"state\": {\"map\": 12, \"zzz\": 1}}")
	expect(Save.read()["map"] == 12, "a good file is read")
	_put("{\"version\": 1, \"state\": {\"map\": 12}, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}")
	expect(Save.read() == Save.defaults(), "a file that is too large is not read")
	Save.write(Save.defaults())


## The real scene opens on files nobody should have written, shows a map, and can be played.
func test_scene_on_hostile_files() -> void:
	var hostile := [
		"{\"version\": 1, \"state\": {\"map\": 999999, \"roads\": {\"0\": \"111\", \"1\": 5, \"2\": null}, \"done\": \"all\", \"helped\": [1], \"finished\": -5, \"look\": 3, \"lang\": \"vi\"}}",
		"{\"version\": 1, \"state\": {\"map\": -3.5, \"roads\": [], \"done\": {\"0\": 77, \"179\": 2}, \"look\": \"night\", \"lang\": \"xx\", \"reduced_motion\": \"yes\"}}",
		"{\"version\": 1, \"state\": {\"map\": 179, \"roads\": {\"179\": \"" + "1".repeat(Parish.board(179).ne) + "\"}, \"helped\": {\"179\": true}}}",
		"{\"version\": 1, \"state\": {\"map\": 4, \"roads\": {\"4\": \"" + QaStage.whole(4) + "\"}}}",
		"\u0000\u0001\u0002",
	]
	for k in hostile.size():
		_put(hostile[k])
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		for _i in 4:
			await process_frame
		expect(app.board != null and app.index >= 0 and app.index < Parish.count() and app.road.size() == app.board.ne, "file %d: a map is open" % k)
		expect(app.field_map.buttons.size() == app.board.w * app.board.h and app.status.text != "", "file %d: it is drawn and the clerk speaks" % k)
		expect(app.done == app.board.is_done(app.road), "file %d: finished is what the rules say" % k)
		if k == 2:
			expect(app.index == 179 and app.laid() == app.board.ne and not app.done and not app.trouble.is_empty(), "every stretch laid: shown with its problems, nothing refused")
			app.on_again()
			expect(app.laid() == 0, "and it can be cleared")
		if k == 3:
			expect(app.index == 4 and app.done and app.data["done"].has("4"), "a finished road found in the file counts as finished")
		if not app.done:
			app.on_hint()
			app.on_hint()
			expect(app.laid() > 0 or k == 2, "file %d: the game can be played" % k)
		expect(app.data["lang"] == "" and app.data["look"] in ["auto", "night"], "file %d: no language or look that does not exist" % k)
		app.queue_free()
		await process_frame
