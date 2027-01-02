extends SceneTree
## Save tests for Sliding Tiles 1.1, part 1: defaults, round trip and hostile input. Part 2 is test_save_b.gd.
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
		{"reduced_motion": "yes"}, {"lang": 12}, {"lang": "x".repeat(40)}, {"earned": "x"},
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
