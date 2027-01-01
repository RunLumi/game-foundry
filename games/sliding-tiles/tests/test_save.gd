extends SceneTree
## Save tests for Sliding Tiles 1.1: defaults, round trip, hostile input, boards, best, migration and backup.
## Run: godot --headless --path . --script res://tests/test_save.gd

const Save = preload("res://scripts/save.gd")
const Trays = preload("res://scripts/trays.gd")
const Rules = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")

const TEST_FILES := ["sliding_tiles_v2.json", "sliding_tiles_v2.json.tmp", "sliding_tiles_v2.json.damaged",
	"sliding_tiles_v1.json", "milestones.json", "best_moves.json", "settings.json", "daily.json"]
const OLD_V1 := "user://sliding_tiles_v1.json"

var checks := 0
var failures := 0


func _initialize() -> void:
	_wipe()
	_defaults()
	_round_trip()
	_hostile()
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
	print("test_save.gd checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func _wipe() -> void:
	for name in TEST_FILES:
		var path: String = "user://" + name
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("test could not write " + path)
		return
	file.store_string(text)
	file.close()


## A position reached by `steps` legal single slides from the board's start, with the steps back.
func _walk(board: Dictionary, steps: int) -> Dictionary:
	var n: int = board["n"]
	var entries: Array = board["start"].duplicate()
	var back: Array = []
	for step in steps:
		var gap: int = entries.find(0)
		var options: Array = [gap - 1, gap + 1, gap - n, gap + n]
		var moved := false
		for i in 4:
			var cell: int = options[(step + i) % 4]
			if cell < 0 or cell >= n * n or Rules.line(n, entries, cell).size() != 1:
				continue
			if not back.is_empty() and cell == back[-1]:
				continue
			entries = Rules.push(n, entries, cell)
			back.append(gap)
			moved = true
			break
		if not moved:
			break
	return {"entries": entries, "back": back}


## The same tiles with two of them swapped: a position that can no longer be solved.
func _swap_tiles(entries: Array) -> Array:
	var out := entries.duplicate()
	var i := 0
	while out[i] == 0:
		i += 1
	var j := i + 1
	while out[j] == 0:
		j += 1
	var held: int = out[i]
	out[i] = out[j]
	out[j] = held
	return out


func _sample_state() -> Dictionary:
	var state := Save.defaults()
	var walk := _walk(Trays.make(7), 9)
	var day_walk := _walk(Trays.day("2026-03-04"), 6)
	state["level"] = 7
	state["boards"] = {"7": {"entries": walk["entries"], "moves": 9, "back": walk["back"]}}
	state["done"] = {"0": true, "3": true}
	state["best"] = {"0": 41}
	state["earned"] = 2
	state["day"] = {"date": "2026-03-04", "entries": day_walk["entries"], "moves": 6,
		"back": day_walk["back"], "open": true}
	state["face"] = "both"
	state["reduced_motion"] = true
	state["lang"] = "de"
	state["badges"] = 1
	return state


func _defaults() -> void:
	var d := Save.defaults()
	_check(Save.clean(d) == d, "defaults survive clean unchanged")
	_check(Save.clean(null) == d, "clean of nothing gives the defaults")
	_check(Save.clean("text") == d, "clean of a string gives the defaults")


func _round_trip() -> void:
	var state := _sample_state()
	_check(Save.clean(state) == state, "sample state is already clean")
	_check(Save.write(state), "write reports success")
	_check(Save.read() == state, "JSON round trip equals the state")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	_check(parsed is Dictionary and parsed.get("version") == 2, "file holds version 2 at its top level")


## Hostile input: each case breaks one part. The level, face and earned values must survive every case
## unless the case itself names them.
func _hostile() -> void:
	var good := _walk(Trays.make(0), 6)
	var start: Array = Trays.make(0)["start"]
	var swapped := _swap_tiles(start)
	var gap: int = good["entries"].find(0)
	var far := 0
	for cell in 9:
		if cell != gap and Rules.line(3, good["entries"], cell).is_empty():
			far = cell
			break
	var good_board := {"entries": good["entries"], "moves": 6, "back": good["back"]}
	var base := {"level": 5, "face": "both", "earned": 3}
	var cases := [
		{"level": "x"}, {"level": NAN}, {"level": 1e300}, {"level": -1}, {"level": Trays.COUNT},
		{"level": 2.5}, {"face": 3}, {"face": "neon"}, {"earned": -5}, {"earned": NAN}, {"earned": 1e300},
		{"boards": []}, {"boards": {"abc": good_board}}, {"boards": {"-1": good_board}},
		{"boards": {"600": good_board}}, {"boards": {"0": 5}}, {"boards": {"0": {"entries": [1, 2, 3]}}},
		{"boards": {"0": {"entries": swapped, "moves": 0, "back": []}}},
		{"boards": {"0": {"entries": [NAN, 1, 2, 3, 4, 5, 6, 7, 0], "moves": 0}}},
		{"boards": {"0": {"entries": [0, 0, 1, 2, 3, 4, 5, 6, 7], "moves": 0}}},
		{"boards": {"0": {"entries": [-1, 1, 2, 3, 4, 5, 6, 7, 0], "moves": 0}}},
		{"boards": {"0": {"entries": good["entries"], "moves": 1e300, "back": []}}},
		{"boards": {"0": {"entries": good["entries"], "moves": "many", "back": []}}},
		{"boards": {"0": {"entries": good["entries"], "moves": 6, "back": ["x"]}}},
		{"boards": {"0": {"entries": good["entries"], "moves": 6, "back": [9]}}},
		{"boards": {"0": {"entries": good["entries"], "moves": 6, "back": good["back"] + [far]}}},
		{"boards": {"0": {"entries": good["entries"], "moves": 6, "back": good["back"] + [gap]}}},
		{"done": "yes"}, {"done": {"0": "yes"}}, {"done": {"x": true}}, {"best": {"0": 0}},
		{"best": {"0": -4}}, {"best": {"0": NAN}}, {"best": {"0": 1e300}}, {"day": 5},
		{"day": {"date": "not-a-date", "entries": good["entries"]}}, {"day": {"date": "2026-02-31"}},
		{"day": {"date": "2026-03-04", "entries": _swap_tiles(Trays.day("2026-03-04")["start"]), "moves": 2}},
		{"reduced_motion": "yes"}, {"lang": 12}, {"lang": "x".repeat(40)}, {"badges": "x"},
	]
	for raw_part in cases:
		var raw := base.duplicate()
		raw.merge(raw_part, true)
		var s := Save.clean(raw)
		_check(s.size() == Save.defaults().size(), "hostile case keeps every key: %s" % str(raw_part))
		if not raw_part.has("level"):
			_check(s["level"] == 5, "hostile case keeps level: %s" % str(raw_part))
		if not raw_part.has("face"):
			_check(s["face"] == "both", "hostile case keeps face: %s" % str(raw_part))
		if not raw_part.has("earned"):
			_check(s["earned"] == 3, "hostile case keeps earned: %s" % str(raw_part))
	_hostile_specifics(good_board, good)


func _hostile_specifics(good_board: Dictionary, good: Dictionary) -> void:
	var mixed := Save.clean({"boards": {"0": good_board, "abc": good_board, "1": {"entries": [1]}}})
	_check(mixed["boards"].keys() == ["0"], "only the bad boards are dropped")
	_check(mixed["boards"]["0"]["entries"] == good["entries"], "kept board entries are ints and unchanged")
	var unreplayable := Save.clean({"boards": {"0": {"entries": good["entries"], "moves": 6,
		"back": good["back"] + [good["entries"].find(0)]}}})
	_check(unreplayable["boards"]["0"]["back"].is_empty(), "back that cannot replay becomes []")
	_check(unreplayable["boards"]["0"]["moves"] == 6, "moves are kept when back is dropped")
	var day := Save.clean({"day": {"date": "2026-03-04", "entries": _swap_tiles(Trays.day("2026-03-04")["start"])}})
	_check(day["day"]["date"] == "2026-03-04" and day["day"]["entries"].is_empty(), "bad day entries keep the date only")
	var bad_date := Save.clean({"day": {"date": "2026-13-01", "entries": []}})
	_check(bad_date["day"] == Save.defaults()["day"], "bad date drops the whole day")
	var at_start := Save.clean({"boards": {"0": {"entries": start_entries(), "moves": 0, "back": []}}})
	_check(at_start["boards"].is_empty(), "a board at its start is not kept")


func start_entries(index: int = 0) -> Array:
	return Trays.make(index)["start"].duplicate()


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
