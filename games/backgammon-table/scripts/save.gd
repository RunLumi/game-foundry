extends RefCounted
## The save file: reading, writing, and turning whatever is in it into safe values.

const Record = preload("res://scripts/record.gd")
const NEW_LEVEL := 1
const LEVELS := 4
## 1.0.0 had three levels. Its Easy moved at random and becomes Beginner; Medium is about as
## strong as before (tests/test_levels.gd); who chose Hard wanted the hardest.
const FROM_1_0 := [0, 2, 3]


static func write(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var text := JSON.stringify({"version": 1, "state": v})
	f.store_string(text)
	f.close()
	# On a full phone a write can come up short; keep the old save then.
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		push_warning("Save failed: short write")
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 400000:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = parser.data
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


static func is_num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))


static func whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if is_num(v) else fallback


## Settings and records, each with its default when missing or damaged.
static func parse(s: Dictionary) -> Dictionary:
	var scores := [0, 0]
	var sc: Variant = s.get("scores")
	if sc is Array and sc.size() == 2:
		scores = [whole(sc[0], 0, 99999, 0), whole(sc[1], 0, 99999, 0)]
	var played := whole(s.get("games_played"), 0, 1000000, 0)
	var level := whole(s.get("level"), 0, LEVELS - 1, NEW_LEVEL)
	if is_num(s.get("level")) and not s.has("levels"):
		level = FROM_1_0[mini(level, FROM_1_0.size() - 1)]
	return {"game_no": whole(s.get("game_no"), 1, 999999, 1), "scores": scores, "level": level,
		"reduced_motion": s.get("reduced_motion", false) == true, "auto_move": s.get("auto_move", true) != false,
		"gammon_double": s.get("gammon_double", false) == true, "games_played": played,
		"games_won": whole(s.get("games_won"), 0, played, 0), "rolled": Record.parse_dice(s.get("rolled"))}


## Steps of the first-game guide already done: none for a new player, all when unreadable.
static func coach(s: Dictionary, steps: int) -> int:
	return 0 if s.is_empty() else whole(s.get("coach"), 0, steps, steps)
