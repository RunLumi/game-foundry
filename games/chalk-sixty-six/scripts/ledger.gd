extends RefCounted
## What Chalk Sixty-Six remembers between launches: one JSON file, user://slate.json, holding
## the settings, the Bummerl in progress, the hand in progress (the engine's own state, which is
## plain data) with the fingerprint of its pack, the last finished hand for "Open the pack", and
## the tally.
##
## Written after every move: first to a side file, then swapped in, and the file it replaces is
## kept as slate.bak. Each file carries a checksum of its body. A file that is cut short, is not
## JSON, fails its checksum or holds a hand the rules do not accept is set aside, and the game
## falls back to the backup, and after that to a clean slate. It never crashes on a bad file.
const FILE := "user://slate.json"
const BACKUP := "user://slate.bak"
const SIDE := "user://slate.tmp"
const FORMAT := 1

## Every setting with its default. Unknown keys in a file are dropped, wrong types replaced.
const DEFAULTS := {
	"lang": "",
	"level": 1,          # who sits across from the next deal on (0 Poldi, 1 Resi, 2 Franz)
	"playing": 1,        # who sits across in the hand on the table
	"count_points": true,
	"four_colour": false,
	"reduce_motion": false,
	"single_tap": false,
	"coach": 0,
	"hands_played": 0,
	"dots_me": 0,
	"dots_them": 0,
	"pack_seen": true,   # has "Open the pack" been opened for the last finished hand?
}

## What happened at the last load: "fresh", "loaded", "backup" or "reset" (both files unusable).
static var last_load := "fresh"


static func blank() -> Dictionary:
	return {"settings": DEFAULTS.duplicate(), "match": {}, "hand": {}, "last_hand": {}, "tally": {}, "nudge": {}, "hint": {}, "print": ""}


static func _sum(body: String) -> String:
	return body.sha256_text().left(16)


## `accepts` is asked whether a saved hand is one the rules can go on with.
static func read(accepts: Callable = Callable()) -> Dictionary:
	var any := false
	for pair in [[FILE, "loaded"], [BACKUP, "backup"]]:
		if not FileAccess.file_exists(pair[0]):
			continue
		any = true
		var got := _parse(FileAccess.get_file_as_string(pair[0]), accepts)
		if not got.is_empty():
			last_load = pair[1]
			return got
	last_load = "reset" if any else "fresh"
	return blank()


static func _parse(text: String, accepts: Callable) -> Dictionary:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var wrap: Dictionary = json.data
	if int(wrap.get("format", 0)) != FORMAT or typeof(wrap.get("body")) != TYPE_STRING:
		return {}
	var body_text: String = wrap["body"]
	if _sum(body_text) != str(wrap.get("sum", "")):
		return {}
	var inner := JSON.new()
	if inner.parse(body_text) != OK or typeof(inner.data) != TYPE_DICTIONARY:
		return {}
	return _clean(inner.data, accepts)


static func _clean(raw: Dictionary, accepts: Callable) -> Dictionary:
	var out := blank()
	var settings: Variant = raw.get("settings")
	if typeof(settings) == TYPE_DICTIONARY:
		for key: String in DEFAULTS:
			var v: Variant = (settings as Dictionary).get(key)
			match typeof(DEFAULTS[key]):
				TYPE_BOOL:
					if typeof(v) == TYPE_BOOL:
						out["settings"][key] = v
				TYPE_INT:
					# A count that is negative or absurd is a damaged one: the default stands.
					if typeof(v) in [TYPE_INT, TYPE_FLOAT] and v >= 0 and v <= 1000000000 and float(v) == floorf(float(v)):
						out["settings"][key] = int(v)
				TYPE_STRING:
					if typeof(v) == TYPE_STRING:
						out["settings"][key] = v
	out["settings"]["level"] = clampi(int(out["settings"]["level"]), 0, 2)
	out["settings"]["playing"] = clampi(int(out["settings"]["playing"]), 0, 2)
	out["settings"]["coach"] = clampi(int(out["settings"]["coach"]), 0, 3)
	for key in ["match", "hand", "last_hand", "tally", "nudge", "hint"]:
		if typeof(raw.get(key)) == TYPE_DICTIONARY:
			out[key] = whole_numbers(raw[key])
	if typeof(raw.get("print")) == TYPE_STRING:
		out["print"] = raw["print"]
	# A hand or a Bummerl the rules cannot go on with is dropped; the settings and tally stay.
	if accepts.is_valid():
		if not (out["hand"] as Dictionary).is_empty() and not accepts.call("hand", out["hand"]):
			out["hand"] = {}
		if not (out["match"] as Dictionary).is_empty() and not accepts.call("match", out["match"]):
			out["match"] = {}
			out["hand"] = {}
		if not (out["last_hand"] as Dictionary).is_empty() and not accepts.call("hand", out["last_hand"]):
			out["last_hand"] = {}
	return out


## JSON has one kind of number. The engine's states hold whole numbers only, so every number
## that is whole comes back as an int, all the way down.
static func whole_numbers(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if is_equal_approx(v, roundf(v)) and absf(v) < 9.0e15 else v
		TYPE_ARRAY:
			var list: Array = []
			for item: Variant in v:
				list.append(whole_numbers(item))
			return list
		TYPE_DICTIONARY:
			var d := {}
			for k: Variant in v:
				d[k] = whole_numbers(v[k])
			return d
	return v


static func write(data: Dictionary) -> bool:
	var body := JSON.stringify(data)
	var text := JSON.stringify({"format": FORMAT, "sum": _sum(body), "body": body})
	var f := FileAccess.open(SIDE, FileAccess.WRITE)
	if f == null:
		push_warning("The slate could not be saved: %s" % FileAccess.get_open_error())
		return false
	f.store_string(text)
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists("slate.json"):
		dir.remove("slate.bak")
		dir.rename("slate.json", "slate.bak")
	return dir.rename("slate.tmp", "slate.json") == OK


static func wipe() -> void:
	for path in [FILE, BACKUP, SIDE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	last_load = "fresh"
