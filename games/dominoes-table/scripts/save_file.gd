extends RefCounted
## The save on this device: written to a second file first, so a crash never leaves half a save.

const MAX_BYTES := 1000000


static func write(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var text := JSON.stringify({"version": 1, "state": v})
	f.store_string(text)
	f.close()
	# On a full phone the write can come up short; keep the old save then.
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		push_warning("Save failed: short write")
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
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


## A whole number from a save, kept inside its bounds; anything else gives the fallback.
static func int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if is_num(v) else fallback
