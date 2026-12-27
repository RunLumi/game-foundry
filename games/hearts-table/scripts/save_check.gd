extends RefCounted
## Reading a save: every value is checked before it is used. Pure; the host keeps the state.

const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")

const PHASES := ["pass", "play", "trick"]


static func is_num(v: Variant) -> bool:
	return v is int or v is float


static func flag(v: Variant) -> bool:
	return v is bool and v


static func int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


static func int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	var n: Variant = int_in(v, lo, hi)
	return int(n) if n != null else fallback


static func scores(v: Variant) -> Array:
	var out: Array = []
	if v is Array and v.size() == 4:
		for x in v:
			var n: Variant = int_in(x, 0, 5000)
			if n != null:
				out.append(int(n))
	return out if out.size() == 4 else [0, 0, 0, 0]


static func card_list(v: Variant, hi: int = 51) -> Variant:
	if not (v is Array):
		return null
	var out: Array = []
	for x in v:
		var n: Variant = int_in(x, 0, hi)
		if n == null:
			return null
		out.append(n)
	return out


static func lists(v: Variant, hi: int = 51) -> Variant:
	if not (v is Array) or v.size() != 4:
		return null
	var out: Array = []
	for x in v:
		var cl: Variant = card_list(x, hi)
		if cl == null:
			return null
		out.append(cl)
	return out


## A saved hand, checked and complete, or {} when anything is in doubt. Saves from 1.0.0 and
## 1.0.1 have no log, no practice mark and (1.0.0) no moon mark; they load all the same.
static func hand(h: Variant) -> Dictionary:
	if not (h is Dictionary):
		return {}
	var ph: Variant = h.get("phase")
	if not ph in PHASES:
		return {}
	var hands: Variant = lists(h.get("hands"))
	var won: Variant = lists(h.get("won"))
	var voids: Variant = lists(h.get("voids"), 3)
	var trick: Variant = card_list(h.get("trick"))
	var seen: Variant = card_list(h.get("seen"))
	var received: Variant = card_list(h.get("received"))
	var leader: Variant = int_in(h.get("leader"), 0, 3)
	var turn: Variant = int_in(h.get("turn"), 0, 3)
	var dir: Variant = int_in(h.get("pass_dir"), 0, 3)
	var moon: Variant = int_in(h.get("moon_noted", -1), -1, 3)
	if null in [hands, won, voids, trick, seen, received, leader, turn, dir, moon] or trick.size() > 4:
		return {}
	# Every card is either in a hand or already seen; nothing repeats.
	var all: Dictionary = {}
	for cl in hands:
		if cl.size() > 13:
			return {}
		for c in cl:
			all[c] = true
	for c in seen:
		all[c] = true
	if all.size() != 52 or (seen.size() - trick.size()) % 4 != 0:
		return {}
	if ph == "pass" and not seen.is_empty():
		return {}
	for cl in won:
		for c in cl:
			if not c in seen or R.points_of(c) == 0:
				return {}
	return {"hands": hands, "won": won, "voids": voids, "trick": trick, "seen": seen, "received": received,
		"leader": int(leader), "turn": int(turn), "pass_dir": int(dir), "moon_noted": int(moon),
		"broken": flag(h.get("broken")), "phase": str(ph), "practice": flag(h.get("practice")),
		"log": HandLog.valid(h.get("log"))}
