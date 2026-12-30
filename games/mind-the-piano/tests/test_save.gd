extends SceneTree
## Saved data (scripts/save.gd): the defaults; a round trip; junk of every type in every field falls
## back to its default; illegal moves are dropped but the records are kept; a record below the least
## moves of its room is dropped; backup and restore are equal; restore refuses other games, other
## versions, other shapes and huge text; an unreadable file loads as a fresh start; a write goes
## through a .tmp file and leaves none behind. Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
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
	test_round_trip()
	test_junk_in_every_field()
	test_illegal_moves_dropped_best_kept()
	test_best_below_least_dropped()
	test_backup_restore()
	test_restore_refuses()
	test_unreadable_file_is_fresh_start()
	test_write_uses_tmp()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The first `n` moves of the shortest way out of room i, as [piece, anchor] pairs.
func shortest_moves(i: int, n: int) -> Array:
	var r: Dictionary = R.room(i)
	var pos: PackedInt32Array = r["start"]
	var out: Array = []
	for _k in n:
		var nx := Guide.next(r, pos)
		if nx.is_empty():
			break
		out.append([int(nx["piece"]), int(nx["to"])])
		pos = R.slide(r, pos, int(nx["piece"]), int(nx["to"]))
	return out


func sample() -> Dictionary:
	return {"room": 13, "moves": shortest_moves(13, 3), "best": {"0": 3, "13": 12}, "open": {"20": shortest_moves(20, 4)}, "finished": 2,
		"reduced_motion": true, "look": "dusk", "lang": "de"}


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d == {"room": 0, "moves": [], "best": {}, "open": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""},
		"the defaults are room 0, no moves, no records, motion off, automatic look, device language")
	expect(Save.clean(null) == d, "a missing save is the defaults")
	expect(Save.clean([]) == d, "a save that is not a dictionary is the defaults")


func test_round_trip() -> void:
	var d := sample()
	expect(Save.clean(d) == d, "clean keeps a valid save unchanged")
	Save.write(d)
	expect(Save.read() == d, "write then read gives the same save")
	Save.write(Save.defaults())


func test_junk_in_every_field() -> void:
	var d := Save.defaults()
	var junk := {
		"room": [null, "3", 3.5, -1, R.count(), [], {}, NAN, true, "room"],
		"finished": [null, "2", 1.5, -1, 9999999 + 1, [], NAN, false],
		"reduced_motion": [null, "true", 1, 0.0, [], "yes"],
		"look": [null, "night", 1, "", "DAY", []],
		"lang": [null, "xx", 5, [], "EN"],
		"best": [null, "x", [], 5, {"0": "3"}, {"0": 1.5}, {"0": -2}, {"0": NAN}],
		"moves": [null, "moves", {}, [1, 2], [[0]], [[0, 1, 2]], [["a", "b"]], [[0, 99]]],
	}
	for key in junk:
		for value in junk[key]:
			var raw := Save.defaults()
			raw[key] = value
			var out := Save.clean(raw)
			expect(out[key] == d[key], "junk %s in %s falls back to its default (%s)" % [str(value), key, str(out[key])])


func test_illegal_moves_dropped_best_kept() -> void:
	var raw := sample()
	raw["moves"] = [[0, 99], [1, 2]]
	var out := Save.clean(raw)
	expect(out["moves"] == [], "an illegal move list is dropped")
	expect(out["best"] == {"0": 3, "13": 12}, "the records are kept when the open room's moves are dropped")
	expect(out["room"] == 13, "the open room is kept when its moves are dropped")


func test_best_below_least_dropped() -> void:
	var least := int(R.room(0)["min"])
	var raw := sample()
	raw["best"] = {"0": least - 1, "1": int(R.room(1)["min"]), "2": 9999999 + 1}
	var out := Save.clean(raw)
	expect(not out["best"].has("0"), "a record below the least moves of its room is dropped")
	expect(out["best"].has("1"), "a record equal to the least moves is kept")
	expect(not out["best"].has("2"), "a record above the limit is dropped")


func test_backup_restore() -> void:
	var d := sample()
	var text := Save.backup(d)
	expect(text.length() > 0 and JSON.parse_string(text) is Dictionary, "the backup is readable JSON")
	expect(Save.restore(text) == d, "restore gives back what backup saved")
	var parsed: Dictionary = JSON.parse_string(text)
	expect(parsed.get("game") == Save.NAME, "the backup names the game")
	expect(parsed.get("display") is Dictionary, "the backup carries the display settings")


func test_restore_refuses() -> void:
	var state := sample()
	var other_game := JSON.stringify({"game": "Other Game", "version": 1, "state": state})
	expect(Save.restore(other_game).is_empty(), "restore refuses another game's JSON")
	var other_version := JSON.stringify({"game": Save.NAME, "version": 2, "state": state})
	expect(Save.restore(other_version).is_empty(), "restore refuses another version")
	var string_version := JSON.stringify({"game": Save.NAME, "version": "1", "state": state})
	expect(Save.restore(string_version).is_empty(), "restore refuses a version that is not a number")
	var no_state := JSON.stringify({"game": Save.NAME, "version": 1, "state": []})
	expect(Save.restore(no_state).is_empty(), "restore refuses a backup without a state")
	expect(Save.restore("not json at all").is_empty(), "restore refuses text that is not JSON")
	expect(Save.restore("").is_empty(), "restore refuses empty text")
	var huge := "x".repeat(Save.MAX_BYTES + 1)
	expect(Save.restore(huge).is_empty(), "restore refuses text over the size limit")
	var padded := Save.backup(state) + " ".repeat(Save.MAX_BYTES)
	expect(Save.restore(padded).is_empty(), "restore refuses a real backup padded over the size limit")


func test_unreadable_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{this is not a save")
	f.close()
	expect(Save.read() == Save.defaults(), "an unreadable file loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": sample()}))
	f.close()
	expect(Save.read() == Save.defaults(), "a save of another version loads as a fresh start")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("x".repeat(Save.MAX_BYTES + 10))
	f.close()
	expect(Save.read() == Save.defaults(), "a file over the size limit loads as a fresh start")
	Save.write(Save.defaults())


func test_write_uses_tmp() -> void:
	var first := sample()
	expect(Save.write(first), "a write succeeds")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "no .tmp file is left behind after a write")
	expect(Save.read() == first, "the written save is read back")
	var tmp_dir := ProjectSettings.globalize_path(Save.PATH + ".tmp")
	DirAccess.make_dir_absolute(tmp_dir)
	var second := Save.defaults()
	second["room"] = 2
	expect(not Save.write(second), "a write that cannot use its .tmp file fails")
	expect(Save.read() == first, "a failed write leaves the saved data as it was")
	DirAccess.remove_absolute(tmp_dir)
	expect(Save.write(second) and Save.read() == second, "the write works again once the .tmp file is out of the way")
