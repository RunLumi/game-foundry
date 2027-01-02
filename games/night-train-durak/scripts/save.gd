extends RefCounted
## The save: user://playtest_v1.json, {"version":1,"state":{...}}, written to a temporary file
## and renamed. Every loaded field is checked; anything odd loads as a fresh game.
const Rules = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

const PATH := "user://playtest_v1.json"
const VERSION := 1
const COACH_DONE := 7
const STAT_KEYS := ["hands", "fool", "draws", "epaulettes", "stations", "teas"]


static func fresh() -> Dictionary:
	return {
		"game": {}, "players": 2, "level": 1,
		"opts": {"transfer": false, "neighbours_only": false, "first_five": true},
		"coach": 0, "lang": "", "reduce_motion": false, "four_colour": false, "punch": true,
		"stats": {"hands": 0, "fool": 0, "draws": 0, "epaulettes": 0, "stations": 0, "teas": 0},
		"last_fool": -1, "hand_no": 0, "journey": 0, "hint": {}, "scored": false,
		"nudge": {"asked": false, "allowed": false, "open": true, "station": true, "ignored": 0, "sent": [], "lines": {}},
	}


static func write(data: Dictionary) -> bool:
	var tmp := PATH + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": VERSION, "state": data}))
	file.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(PATH.get_file()):
		dir.remove(PATH.get_file())
	return dir.rename(tmp.get_file(), PATH.get_file()) == OK


## The saved blob exactly as it is on disk ({} when there is none or it cannot be read).
static func read_raw() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


## A checked copy of what is on disk; fresh() when the file is missing, old or damaged.
static func read() -> Dictionary:
	return checked(read_raw())


static func checked(raw: Variant) -> Dictionary:
	var out := fresh()
	if typeof(raw) != TYPE_DICTIONARY or not _is_whole(raw.get("version")) or int(raw["version"]) != VERSION:
		return out
	var s: Variant = raw.get("state")
	if typeof(s) != TYPE_DICTIONARY:
		return out
	# The hand on the table decides: without a sound one, nothing else in the file is trusted.
	var game: Variant = s.get("game")
	if typeof(game) != TYPE_DICTIONARY or game.is_empty() or not Rules.valid(game):
		return out
	out["game"] = Rules.normalised(game)
	out["players"] = _int_in(s.get("players"), 2, 4, 2)
	out["level"] = _int_in(s.get("level"), 0, 2, 1)
	var opts: Variant = s.get("opts")
	if typeof(opts) == TYPE_DICTIONARY:
		for key in out["opts"]:
			if typeof(opts.get(key)) == TYPE_BOOL:
				out["opts"][key] = opts[key]
	out["coach"] = _int_in(s.get("coach"), 0, COACH_DONE, COACH_DONE)
	if typeof(s.get("lang")) == TYPE_STRING and (s["lang"] == "" or I18n.is_known(s["lang"])):
		out["lang"] = s["lang"]
	for key in ["reduce_motion", "four_colour", "punch", "scored"]:
		if typeof(s.get(key)) == TYPE_BOOL:
			out[key] = s[key]
	var stats: Variant = s.get("stats")
	if typeof(stats) == TYPE_DICTIONARY:
		for key in STAT_KEYS:
			out["stats"][key] = _int_in(stats.get(key), 0, 1000000, 0)
	out["last_fool"] = _int_in(s.get("last_fool"), -1, 3, -1)
	out["hand_no"] = _int_in(s.get("hand_no"), 0, 100000000, 0)
	out["journey"] = _int_in(s.get("journey"), 0, 2147483647, 0)
	out["hint"] = _hint(s.get("hint"))
	var nudge: Variant = s.get("nudge")
	if typeof(nudge) == TYPE_DICTIONARY:
		for key in ["asked", "allowed", "open", "station"]:
			if typeof(nudge.get(key)) == TYPE_BOOL:
				out["nudge"][key] = nudge[key]
		out["nudge"]["ignored"] = _int_in(nudge.get("ignored"), 0, 100, 0)
		if typeof(nudge.get("sent")) == TYPE_ARRAY:
			for d: Variant in (nudge["sent"] as Array).slice(-40):
				if _is_whole(d):
					out["nudge"]["sent"].append(int(d))
		if typeof(nudge.get("lines")) == TYPE_DICTIONARY:
			for key: Variant in nudge["lines"]:
				if typeof(key) == TYPE_STRING and key.length() < 40 and _is_whole(nudge["lines"][key]) and out["nudge"]["lines"].size() < 80:
					out["nudge"]["lines"][key] = int(nudge["lines"][key])
	return out


## The last hint, kept for "Why?": a reason key and the cards it pointed at.
static func _hint(x: Variant) -> Dictionary:
	if typeof(x) != TYPE_DICTIONARY or typeof(x.get("why")) != TYPE_STRING or not str(x["why"]).begins_with("why_"):
		return {}
	var out := {"why": str(x["why"]).left(40), "cards": []}
	if typeof(x.get("cards")) == TYPE_ARRAY:
		for c: Variant in (x["cards"] as Array).slice(0, 4):
			if _is_whole(c) and int(c) >= 0 and int(c) < 36:
				out["cards"].append(int(c))
	return out


static func _is_whole(x: Variant) -> bool:
	if typeof(x) == TYPE_INT:
		return true
	return typeof(x) == TYPE_FLOAT and is_finite(x) and x == floorf(x) and absf(x) < 9.0e15


static func _int_in(x: Variant, low: int, high: int, fallback: int) -> int:
	if not _is_whole(x):
		return fallback
	var n := int(x)
	return n if n >= low and n <= high else fallback


static func clear() -> void:
	for path in [PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
