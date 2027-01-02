extends "res://tests/test_save.gd"
## Save tests for Sliding Tiles 1.1, part 2: boards, steps back, best and done, the next board, damaged
## files, migration from 1.0 and backup. Helpers come from test_save.gd.


func _initialize() -> void:
	_wipe()
	_with_board()
	_back_cap()
	_best_and_done()
	_next_open()
	_damaged()
	_migration()
	_migration_parts()
	_backup_restore()
	_restore_refusals()
	_wipe()
	print("test_save_b.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _with_board() -> void:
	var state := Save.defaults()
	var walk := _walk(Trays.make(0), 4)
	var part := {"entries": walk["entries"], "moves": 4, "back": walk["back"]}
	var before := state.duplicate(true)
	var part_before := part.duplicate(true)
	var after := Save.with_board(state, 0, part)
	_check(state == before, "with_board does not change the state argument")
	_check(part == part_before, "with_board does not change the part argument")
	_check(Save.board(after, 0)["entries"] == walk["entries"], "with_board stores the entries")
	_check(Save.board(after, 0)["moves"] == 4, "with_board stores the moves")
	var reset := Save.with_board(after, 0, {"entries": start_entries(), "moves": 0, "back": []})
	_check(not reset["boards"].has("0"), "a board back at its start is erased")
	_check(Save.board(reset, 0)["entries"] == start_entries(), "an unkept board starts from its start")


func _back_cap() -> void:
	var board := Trays.make(0)
	var walk := _walk(board, 450)
	_check(walk["back"].size() == 450, "walk of 450 slides is long enough")
	var state := Save.with_board(Save.defaults(), 0, {"entries": walk["entries"], "moves": 450,
		"back": walk["back"]})
	var back: Array = state["boards"]["0"]["back"]
	_check(back.size() == 400, "back is capped at 400")
	_check(back == walk["back"].slice(50), "the oldest steps are the ones dropped")
	_check(Save.clean(state) == state, "capped state is clean and still replays")
	var raw := Save.clean({"boards": {"0": {"entries": walk["entries"], "moves": 450, "back": walk["back"]}}})
	_check(raw["boards"]["0"]["back"].size() == 400, "clean caps a long back too")
	var at: Array = walk["entries"]
	var replays := true
	for i in range(back.size() - 1, -1, -1):
		at = Rules.push(board["n"], at, back[i])
		replays = replays and not at.is_empty()
	_check(replays, "every capped step replays from the current board")


func _best_and_done() -> void:
	var s := Save.defaults()
	s = Save.with_done(s, 0, 30, true)
	_check(s["done"].has("0") and s["best"]["0"] == 30, "first fresh solve records best")
	s = Save.with_done(s, 0, 40, true)
	_check(s["best"]["0"] == 30, "a worse solve does not raise best")
	s = Save.with_done(s, 0, 20, true)
	_check(s["best"]["0"] == 20, "a better solve lowers best")
	s = Save.with_done(s, 0, 5, false)
	_check(s["best"]["0"] == 20, "a solve that is not fresh does not record best")
	s = Save.with_done(s, 1, 0, true)
	_check(s["done"].has("1") and not s["best"].has("1"), "zero moves are not a best")
	s = Save.with_done(s, 2, 9, false)
	_check(s["done"].has("2") and not s["best"].has("2"), "not fresh: done but no best")


func _next_open() -> void:
	var s := Save.defaults()
	_check(Save.next_open(s, 0) == 1, "next open after 0 is 1")
	_check(Save.next_open(s, 179) == 0, "next open wraps round to the first board of the book")
	_check(Save.next_open(s, 419) == 340, "next open wraps within book 2")
	for i in range(0, 179):
		s = Save.with_done(s, i, 0, false)
	_check(Save.next_open(s, 5) == 179, "next open skips done boards")
	s = Save.with_done(s, 179, 0, false)
	_check(Save.next_open(s, 5) == -1, "a finished book gives -1")
	_check(Save.done_in(s, 0) == 180, "done_in counts the book")
	_check(Save.done_in(s, 1) == 0, "done_in counts only its own book")


func _damaged() -> void:
	_wipe()
	_write_text(Save.PATH, "{ not json")
	var state := Save.read()
	_check(state == Save.defaults(), "an unreadable file gives the defaults")
	_check(FileAccess.file_exists(Save.PATH + ".damaged"), "an unreadable file is moved to .damaged")
	_check(not FileAccess.file_exists(Save.PATH), "the unreadable file is not written over")
	_check(FileAccess.get_file_as_string(Save.PATH + ".damaged") == "{ not json", "the .damaged copy is the original text")
	_wipe()
	_write_text(Save.PATH, JSON.stringify({"version": 1, "level": 3}))
	_check(Save.read() == Save.defaults(), "a version 1 text in the v2 file is unreadable")
	_check(FileAccess.file_exists(Save.PATH + ".damaged"), "a wrong version is moved aside too")


func _v1_entries() -> Dictionary:
	return _walk(Trays.make(11), 12)


func _migration() -> void:
	_wipe()
	var walk := _v1_entries()
	_write_text(OLD_V1, JSON.stringify({"version": 1, "level": 11, "unlocked": 12, "entries": walk["entries"]}))
	_write_text("user://milestones.json", JSON.stringify({"solved": ["0", "1", "2", "3", "4", "5", "6", "7",
		"8", "9", "12", "13", "daily-2026-01-02", "daily-2026-01-03"]}))
	_write_text("user://best_moves.json", JSON.stringify({"3": 42, "179": 7, "180": 5, "x": 3, "5": 0}))
	_write_text("user://settings.json", JSON.stringify({"reduced_motion": true}))
	var state := Save.read()
	_check(state["level"] == 11, "migration keeps the level")
	_check(Save.board(state, 11)["entries"] == walk["entries"], "migration keeps the open half-solved board")
	_check(Save.board(state, 11)["moves"] == 0 and Save.board(state, 11)["back"].is_empty(), "migrated board has no moves or back")
	_check(Save.done_in(state, 0) == 13, "boards 0 to 10 and the milestone keys 12 and 13 are done")
	_check(not state["done"].has("11"), "the unlocked board is not done")
	_check(state["earned"] == 14, "earned keeps all 14 solved keys")
	_check(state["best"].size() == 2 and state["best"]["3"] == 42 and state["best"]["179"] == 7, "best moves migrate, bad keys dropped")
	_check(state["reduced_motion"] == true, "reduced motion migrates")
	_check(state["face"] == "numbers" and state["lang"] == "", "new fields take their defaults")
	_check(FileAccess.file_exists(OLD_V1), "the version 1 file stays where it is")
	_check(not FileAccess.file_exists(Save.PATH), "read does not write the migrated state")


func _migration_parts() -> void:
	_wipe()
	_write_text(OLD_V1, JSON.stringify({"version": 1, "level": 3, "unlocked": 5, "entries": start_entries(3)}))
	var only := Save.read()
	_check(only["level"] == 3 and only["boards"].is_empty(), "a board at its start is not migrated")
	_check(Save.done_in(only, 0) == 4 and only["earned"] == 4, "earned follows the done boards when milestones are missing")
	_check(only["best"].is_empty() and only["reduced_motion"] == false, "missing best and settings give defaults")
	_wipe()
	_write_text(OLD_V1, "{oops")
	_write_text(Save.SETTINGS_PATH, JSON.stringify({"reduced_motion": true}))
	var broken := Save.read()
	_check(broken["level"] == 0 and broken["boards"].is_empty() and broken["done"].is_empty(), "a broken version 1 file gives no progress")
	_check(broken["reduced_motion"] == true, "a good settings file still applies when version 1 is broken")
	_write_text("user://milestones.json", "[[")
	_write_text("user://best_moves.json", "nope")
	_write_text("user://settings.json", "{")
	_write_text(OLD_V1, JSON.stringify({"version": 1, "level": 2, "unlocked": 4, "entries": start_entries(2)}))
	var all_broken := Save.read()
	_check(all_broken["earned"] == 3 and all_broken["best"].is_empty() and all_broken["reduced_motion"] == false,
		"broken milestones, best moves and settings each give defaults")
	_check(FileAccess.file_exists("user://milestones.json") and FileAccess.file_exists("user://settings.json"),
		"broken old files are left in place")
	_wipe()
	_check(Save.read() == Save.defaults(), "no files at all gives the defaults")


func _backup_restore() -> void:
	_wipe()
	var state := _sample_state()
	_write_text(Daily.PATH, JSON.stringify({"solved": ["2026-03-01"], "streak": 1, "best": 1, "last": "2026-03-01"}))
	var text := Save.backup(state)
	var got := Save.restore(text)
	_check(got.get("state") == state, "backup then restore gives an equal state")
	_check(got["days"].get("solved", []) == ["2026-03-01"], "backup keeps the daily record")
	_check(Save.restore(Save.backup(Save.defaults())).get("state") == Save.defaults(), "backup of defaults restores")
	_wipe()
	_check(Save.restore(Save.backup(state))["days"] == {}, "no daily file gives empty days")


func _restore_refusals() -> void:
	_check(Save.restore("hello there").is_empty(), "foreign text is refused")
	_check(Save.restore("{\"a\": 1}").is_empty(), "other JSON is refused")
	_check(Save.restore(JSON.stringify({"game": "Other", "version": 2, "state": {}})).is_empty(), "another game is refused")
	_check(Save.restore(JSON.stringify({"game": "Sliding Tiles", "version": 1, "state": {}})).is_empty(), "an old version is refused")
	_check(Save.restore(JSON.stringify({"game": "Sliding Tiles", "version": 2, "state": 5})).is_empty(), "a state that is not an object is refused")
	_check(Save.restore("x".repeat(3000001)).is_empty(), "text over 3000000 characters is refused")
