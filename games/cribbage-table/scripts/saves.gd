extends RefCounted
## The save file and the checks on what comes out of it. A hand is restored only when all 52 cards
## are accounted for; anything doubtful is refused and a fresh hand is dealt.

const R = preload("res://scripts/rules.gd")


static func write(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


## A saved hand as main.gd's own fields, or {} when anything about it is wrong.
static func valid_round(r: Variant, dealer: int) -> Dictionary:
	if not (r is Dictionary):
		return {}
	var ph: Variant = r.get("phase")
	if ph != "discard" and ph != "peg":
		return {}
	var dl: Variant = int_in(r.get("dealer"), 0, 1)
	var hv: Variant = r.get("hands")
	var kv: Variant = r.get("kept")
	var pv: Variant = r.get("passed")
	if dl == null or int(dl) != dealer or not (hv is Array) or hv.size() != 2 or not (kv is Array) or kv.size() != 2:
		return {}
	if not (pv is Array) or pv.size() != 2 or not (pv[0] is bool) or not (pv[1] is bool):
		return {}
	var h0: Variant = card_list(hv[0])
	var h1: Variant = card_list(hv[1])
	var k0: Variant = card_list(kv[0])
	var k1: Variant = card_list(kv[1])
	var cr: Variant = card_list(r.get("crib"))
	var st: Variant = card_list(r.get("stock"))
	var sq: Variant = card_list(r.get("seq"))
	var sv: Variant = int_in(r.get("starter"), -1, 51)
	var tv: Variant = int_in(r.get("total"), 0, 31)
	var tn: Variant = int_in(r.get("turn"), 0, 1)
	var la: Variant = int_in(r.get("last"), -1, 1)
	if null in [h0, h1, k0, k1, cr, st, sq, sv, tv, tn, la]:
		return {}
	var hand: Array = [h0, h1]
	var kept_new: Array = [k0, k1]
	var starter_new := int(sv)
	var total_new := int(tv)
	if ph == "discard":
		if starter_new != -1 or h0.size() != 6 or h1.size() != 6 or not cr.is_empty() or not sq.is_empty():
			return {}
		if total_new != 0 or not k0.is_empty() or not k1.is_empty() or not all_distinct([h0, h1, st], 52):
			return {}
	else:
		if starter_new < 0 or cr.size() != 4 or k0.size() != 4 or k1.size() != 4:
			return {}
		for p in 2:
			for c in hand[p]:
				if not c in kept_new[p]:
					return {}
		var run := 0
		for c in sq:
			if not (c in k0 or c in k1) or c in h0 or c in h1:
				return {}
			run += R.value(c)
		if run != total_new or not all_distinct([sq], sq.size()):
			return {}
		if not all_distinct([k0, k1, cr, st, [starter_new]], 52):
			return {}
	return {"hands": hand, "kept": kept_new, "crib": cr, "stock": st, "seq": sq, "starter": starter_new, "total": total_new,
		"turn": int(tn), "last": int(la), "passed": [bool(pv[0]), bool(pv[1])], "phase": str(ph)}


## Cards as an Array of ints in 0..51, or null if the list holds anything else.
static func card_list(v: Variant) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = int_in(x, 0, 51)
		if n == null:
			return null
		out.append(n)
	return out


## An int within lo..hi (whole floats accepted), or null.
static func int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not (v is int or v is float):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


## True when the groups hold exactly `want` cards and no card repeats.
static func all_distinct(groups: Array, want: int) -> bool:
	var seen := {}
	var n := 0
	for g in groups:
		for c in g:
			seen[c] = true
			n += 1
	return n == want and seen.size() == want


## A whole number from the save, held within 0..top.
static func count_of(s: Dictionary, key: String, fallback: int, top: int) -> int:
	var v: Variant = s.get(key, fallback)
	return clampi(int(v), 0, top) if v is int or v is float else fallback
