extends RefCounted
## Reads and writes the one save file. A save is written beside the old one and then takes its
## place, so an interrupted write cannot damage it.

const PATH := "user://four_in_a_row_v1.json"
const MAX_BYTES := 100000
const NAME_MAX := 12


static func write(v: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


## The saved state, or {} when there is none or it cannot be read.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = j.data
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


static func is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


static func int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if is_num(v) else fallback


## `size` counts. A list from an older version is shorter: the rest are zero. Anything else
## malformed reads as zero.
static func counts(raw: Variant, size: int, top: int) -> Array:
	var out: Array = []
	out.resize(size)
	out.fill(0)
	if raw is Array and raw.size() <= size:
		for i in raw.size():
			out[i] = int_or(raw[i], 0, top, 0)
	return out


## `size` flags; one malformed entry makes them all false.
static func flags(raw: Variant, size: int) -> Array:
	var out: Array = []
	out.resize(size)
	out.fill(false)
	if not (raw is Array) or raw.size() > size:
		return out
	for v in raw:
		if not (v is bool):
			return out
	for i in raw.size():
		out[i] = raw[i]
	return out


## A name as it may be shown: no control characters, no outer spaces, at most NAME_MAX letters.
static func clean_name(raw: Variant) -> String:
	if not (raw is String):
		return ""
	var out := ""
	for ch in (raw as String):
		if ch.unicode_at(0) >= 0x20 and ch.unicode_at(0) != 0x7F and not (ch.unicode_at(0) in range(0x202A, 0x202F)) \
				and not (ch.unicode_at(0) in range(0x2066, 0x206A)):
			out += ch
	return out.strip_edges().left(NAME_MAX).strip_edges()


## The solved puzzles, one character each, as they are stored.
static func pack(done: Dictionary, size: int) -> String:
	var out := ""
	for i in size:
		out += "1" if done.has(i + 1) else "0"
	return out


static func unpack(raw: Variant, size: int) -> Dictionary:
	var out := {}
	if raw is String:
		for i in mini((raw as String).length(), size):
			if (raw as String)[i] == "1":
				out[i + 1] = true
	return out
