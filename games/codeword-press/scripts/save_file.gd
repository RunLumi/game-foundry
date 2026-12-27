extends RefCounted
## Reads and writes the one save file. A save is written beside the old one and then takes its
## place once it reads back whole, so an interrupted write cannot damage it.

const PATH := "user://playtest_v1.json"
const MAX_BYTES := 262144


static func write(v: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var text := JSON.stringify({"version": 1, "state": v})
	f.store_string(text)
	f.close()
	# A full disk can cut the new file short: the old save stays until the new one reads back whole.
	if FileAccess.get_file_as_string(PATH + ".tmp") != text:
		push_warning("Save failed: the new file is not complete")
		return false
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
