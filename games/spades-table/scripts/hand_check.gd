extends RefCounted
## Checks for saved numbers, lists and hands. Anything doubtful is refused, so a damaged
## save never breaks play: main.gd then deals a fresh hand. Pure functions, no state.

const R = preload("res://scripts/rules.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const LastTrick = preload("res://scripts/last_trick.gd")


static func is_num(v: Variant) -> bool:
	return v is int or v is float


static func int_in(v: Variant, lo: int, hi: int) -> Variant:
	if not is_num(v):
		return null
	var f := float(v)
	if f != floorf(f) or f < lo or f > hi:
		return null
	return int(f)


## True when the turn, bids and cards agree with the phase: bids run from the leader on,
## a play turn follows the cards in the trick, and a full trick waits on its last seat.
static func fits_phase(ph: String, ld: int, tn: int, bid_list: Array, hand_list: Array, tr: Array, sn: Array) -> bool:
	var made := 0
	for b in bid_list:
		if int(b) >= 0:
			made += 1
	var in_hands := 0
	for cl in hand_list:
		in_hands += cl.size()
	for c in tr:
		if not c in sn:
			return false
	if in_hands + sn.size() != 52:
		return false
	if ph == "bid":
		if made >= 4 or not tr.is_empty() or not sn.is_empty():
			return false
		for i in 4:
			if (int(bid_list[(ld + i) % 4]) >= 0) != (i < made):
				return false
		return tn == (ld + made) % 4
	if made < 4:
		return false
	if ph == "play":
		return tr.size() < 4 and tn == (ld + tr.size()) % 4
	return tr.size() == 4 and tn == (ld + 3) % 4


## Reads a saved true/false. Anything else, such as text, counts as false.
static func flag(v: Variant) -> bool:
	return v is bool and v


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


## Two bag counts from 0 to 9, or [] when absent or doubtful (the caller uses the current bags).
static func bags_before(v: Variant) -> Array:
	if not (v is Array) or v.size() != 2:
		return []
	var a: Variant = int_in(v[0], 0, 9)
	var b: Variant = int_in(v[1], 0, 9)
	return [] if a == null or b == null else [int(a), int(b)]


## True when the saved log describes this hand: the dealt cards, split by seat, are the cards
## still held plus the cards played; the bids match; each seat's trick count matches. A log
## that disagrees is dropped by the caller; an empty log is always fine.
static func log_fits(log: Dictionary, hand_list: Array, bid_list: Array, taken: Array, ld: int, tr: Array) -> bool:
	if log.is_empty():
		return true
	var log_bids: Array = log["bids"]
	if log_bids.is_empty():
		if not -1 in bid_list:
			return false
	elif log_bids != bid_list:
		return false
	var played: Array = [[], [], [], []]
	for t in log["tricks"]:
		for i in 4:
			played[(int(t["leader"]) + i) % 4].append(t["cards"][i])
	for i in tr.size():
		played[(ld + i) % 4].append(tr[i])
	for s in 4:
		var dealt: Array = log["hands"][s].duplicate()
		var now: Array = hand_list[s].duplicate()
		now.append_array(played[s])
		dealt.sort()
		now.sort()
		if dealt != now:
			return false
		var won := 0
		for t in log["tricks"]:
			if int(t["winner"]) == s:
				won += 1
		if won != int(taken[s]):
			return false
	return true


## A saved hand, checked and complete, or {} when anything is in doubt. Saves from 1.0.x have
## no log and no practice mark; they load all the same, with an empty log.
static func hand(h: Variant) -> Dictionary:
	if not (h is Dictionary):
		return {}
	var ph: Variant = h.get("phase")
	if not ph in ["bid", "play", "trick"]:
		return {}
	var hv: Variant = h.get("hands")
	if not (hv is Array) or hv.size() != 4:
		return {}
	var new_hands: Array = []
	for x in hv:
		var cl: Variant = card_list(x)
		if cl == null or cl.size() > 13:
			return {}
		new_hands.append(cl)
	var tr: Variant = card_list(h.get("trick"))
	var sn: Variant = card_list(h.get("seen"))
	var bv: Variant = h.get("bids")
	var tv: Variant = h.get("tricks")
	var vv: Variant = h.get("voids")
	var ld: Variant = int_in(h.get("leader"), 0, 3)
	var tn: Variant = int_in(h.get("turn"), 0, 3)
	if null in [tr, sn, ld, tn] or not (bv is Array) or bv.size() != 4 or not (tv is Array) or tv.size() != 4:
		return {}
	if not (vv is Array) or vv.size() != 4 or tr.size() > 4:
		return {}
	var new_bids: Array = []
	var new_tricks: Array = []
	var taken := 0
	for i in 4:
		var b: Variant = int_in(bv[i], -1, 13)
		var t: Variant = int_in(tv[i], 0, 13)
		if b == null or t == null:
			return {}
		new_bids.append(b)
		new_tricks.append(t)
		taken += int(t)
	# Every card is either in a hand or already seen; nothing repeats.
	var all: Dictionary = {}
	for cl in new_hands:
		for c in cl:
			all[c] = true
	for c in sn:
		all[c] = true
	if all.size() != 52 or taken * 4 + tr.size() != sn.size():
		return {}
	if not fits_phase(str(ph), int(ld), int(tn), new_bids, new_hands, tr, sn):
		return {}
	var new_voids: Array = []
	for x in vv:
		var vs: Variant = card_list(x)
		if vs == null or vs.any(func(v: int) -> bool: return v > 3):
			return {}
		new_voids.append(vs)
	var log: Dictionary = HandLog.valid(h.get("log"))
	if not log_fits(log, new_hands, new_bids, new_tricks, int(ld), tr):
		log = {}
	return {"hands": new_hands, "bids": new_bids, "tricks": new_tricks, "trick": tr, "seen": sn,
		"voids": new_voids, "leader": int(ld), "turn": int(tn), "phase": str(ph),
		"broken": flag(h.get("broken", false)), "last_trick": LastTrick.valid(h.get("last_trick")),
		"practice": flag(h.get("practice", false)), "bags_before": bags_before(h.get("bags_before")),
		"log": log}


## Writes the save atomically: a temporary file, then a rename. False when the disk refuses.
static func write_state(path: String, v: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK


## Reads the saved state, or {} when there is no save, it is too big, or it is not ours.
static func read_state(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}
